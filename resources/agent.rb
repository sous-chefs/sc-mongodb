# frozen_string_literal: true

require 'uri'

provides :mongodb_agent
unified_mode true

property :type, String, name_property: true, equal_to: %w(automation backup monitoring)
property :api_key, [String, nil], sensitive: true
property :config, Hash, default: {}, sensitive: true
property :group, [String, nil]
property :package_url, [String, nil], sensitive: true
property :package_checksum, String, regex: /\A[0-9a-fA-F]{64}\z/
property :manage_package, [true, false], default: true
property :service_actions, Array, default: [:enable, :start]
property :user, [String, nil]

default_action :create

action :create do
  settings = agent_config
  Chef::Log.warn 'Found empty MongoDB agent api_key property' if settings['mmsApiKey'].to_s.empty?

  if new_resource.manage_package
    full_file_path = agent_package_path

    directory ::File.dirname(full_file_path) do
      owner 'root'
      group 'root'
      mode '0700'
    end

    remote_file full_file_path do
      source agent_package_url
      checksum new_resource.package_checksum.downcase if new_resource.package_checksum
      sensitive true
      backup false
    end

    package 'logrotate'

    if platform_family?('debian')
      dpkg_package agent_package_name do
        source full_file_path
        action :install
      end
    elsif platform_family?('rhel', 'fedora', 'amazon')
      rpm_package agent_package_name do
        source full_file_path
        action :install
      end
    else
      package agent_package_name do
        source full_file_path
        action :install
      end
    end
  end

  directory '/etc/mongodb-mms' do
    owner 'root'
    group 'root'
    mode '0755'
  end

  directory '/var/log/mongodb-mms' do
    owner agent_user
    group agent_group
    mode '0755'
    only_if { agent_systemd_unit? }
  end

  systemd_unit "#{agent_package_name}.service" do
    content agent_systemd_unit_content
    action :create
    only_if { agent_systemd_unit? }
  end

  file "/etc/init.d/#{agent_package_name}" do
    action :delete
    only_if { agent_systemd_unit? }
  end

  template "/etc/mongodb-mms/#{new_resource.type}-agent.config" do
    source 'mms_agent_config.erb'
    cookbook 'sc-mongodb'
    owner agent_user
    group agent_group
    mode '0600'
    sensitive true
    backup false
    variables(config: settings)
    if new_resource.service_actions.include?(:start)
      notifies :restart, "systemd_unit[#{agent_package_name}.service]", :delayed if agent_systemd_unit?
      notifies :restart, "service[#{agent_package_name}]", :delayed unless agent_systemd_unit?
    end
  end

  systemd_unit "#{agent_package_name}.service" do
    action new_resource.service_actions
    only_if { agent_systemd_unit? }
  end

  service agent_package_name do
    supports start: true, stop: true, restart: true, status: true
    action new_resource.service_actions
    not_if { agent_systemd_unit? }
  end
end

action :delete do
  full_file_path = agent_package_path if new_resource.manage_package

  systemd_unit "#{agent_package_name}.service" do
    action [:stop, :disable, :delete]
    only_if { agent_systemd_unit? }
  end

  service agent_package_name do
    action [:disable, :stop]
    not_if { agent_systemd_unit? }
  end

  file "/etc/mongodb-mms/#{new_resource.type}-agent.config" do
    sensitive true
    backup false
    action :delete
  end

  if new_resource.manage_package
    package agent_package_name do
      action :remove
    end

    file full_file_path do
      backup false
      action :delete
    end
  end
end

action_class do
  include ScMongoDB::Helpers::Defaults

  def agent_user
    new_resource.user || (new_resource.type == 'automation' ? mongodb_user : 'mongodb-mms-agent')
  end

  def agent_group
    new_resource.group || agent_user
  end

  def agent_package_url
    new_resource.package_url || mongodb_agent_package_url(new_resource.type)
  end

  def agent_package_path
    path = ::URI.parse(agent_package_url).path.to_s
    filename = path.split('/').last
    unless filename && !path.end_with?('/') && filename.match?(/\A[\w][\w.+-]*\z/)
      raise ArgumentError, 'Expected an agent package URL ending in a filename'
    end

    ::File.join(Chef::Config[:file_cache_path], agent_package_name, filename)
  rescue ::URI::InvalidURIError
    raise ArgumentError, 'Invalid agent package URL', cause: nil
  end

  def agent_package_name
    "mongodb-mms-#{new_resource.type}-agent"
  end

  def agent_config
    overrides = new_resource.config.transform_keys(&:to_s)
    settings = mongodb_agent_config(new_resource.type, new_resource.api_key).merge(overrides)
    settings.each do |key, value|
      if key.empty? || key.match?(/[=\r\n]/) || value.to_s.match?(/[\r\n]/)
        raise ArgumentError, 'Expected a single-line MongoDB agent setting'
      end
    end
    settings
  end

  def agent_systemd_unit?
    platform?('amazon') && platform_version.to_i >= 2023 && %w(backup monitoring).include?(new_resource.type)
  end

  def agent_systemd_unit_content
    {
      Unit: {
        Description: "MongoDB MMS #{new_resource.type.capitalize} Agent",
        After: 'network-online.target',
        Wants: 'network-online.target',
      },
      Service: {
        Type: 'simple',
        User: agent_user,
        Group: agent_group,
        ExecStart: agent_systemd_exec_start,
        Restart: 'on-failure',
        PIDFile: "/var/run/#{agent_package_name}.pid",
      },
      Install: {
        WantedBy: 'multi-user.target',
      },
    }
  end

  def agent_systemd_exec_start
    flag = new_resource.type == 'backup' ? '-c' : '-conf'
    "/usr/bin/#{agent_package_name} #{flag} /etc/mongodb-mms/#{new_resource.type}-agent.config"
  end
end
