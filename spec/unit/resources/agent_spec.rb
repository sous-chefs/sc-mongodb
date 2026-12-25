# frozen_string_literal: true

require 'spec_helper'

describe 'mongodb_agent' do
  step_into :mongodb_agent

  context 'on Ubuntu 24.04' do
    platform 'ubuntu', '24.04'

    recipe do
      mongodb_agent 'monitoring' do
        api_key 'abc123'
      end
    end

    it { is_expected.to create_remote_file(%r{/mongodb-mms-monitoring-agent_latest_amd64\.ubuntu1604\.deb$}) }
    it { is_expected.to install_package('logrotate') }
    it { is_expected.to install_dpkg_package('mongodb-mms-monitoring-agent') }
    it { is_expected.to create_directory('/etc/mongodb-mms') }
    it { is_expected.to create_template('/etc/mongodb-mms/monitoring-agent.config') }
    it { is_expected.to enable_service('mongodb-mms-monitoring-agent') }
  end

  context 'on Amazon Linux 2023' do
    platform 'amazon', '2023'

    recipe do
      mongodb_agent 'backup' do
        api_key 'abc123'
        service_actions [:enable]
      end
    end

    it { is_expected.to create_remote_file(%r{/mongodb-mms-backup-agent-latest\.x86_64\.rpm$}) }
    it { is_expected.to install_rpm_package('mongodb-mms-backup-agent') }
    it { is_expected.to create_directory('/var/log/mongodb-mms') }
    it { is_expected.to create_systemd_unit('mongodb-mms-backup-agent.service') }
    it { is_expected.to delete_file('/etc/init.d/mongodb-mms-backup-agent') }
    it { is_expected.to enable_systemd_unit('mongodb-mms-backup-agent.service') }
    it { is_expected.not_to enable_service('mongodb-mms-backup-agent') }
  end

  context 'with a pinned package and query string' do
    platform 'ubuntu', '24.04'

    recipe do
      mongodb_agent 'monitoring' do
        package_url 'https://packages.example.org/monitor.deb?version=1'
        package_checksum 'A' * 64
        config(mmsApiKey: 'example', logLevel: 'INFO')
      end
    end

    it 'verifies the requested package and excludes URL parameters from the cache path' do
      expect(chef_run).to create_remote_file(%r{/mongodb-mms-monitoring-agent/monitor\.deb$}).with(checksum: 'a' * 64, sensitive: true, backup: false)
    end

    it 'protects config changes and normalises symbol overrides' do
      path = '/etc/mongodb-mms/monitoring-agent.config'
      expect(chef_run).to create_template(path).with(sensitive: true, backup: false, mode: '0600')
      expect(chef_run.template(path).variables[:config]).to include('mmsApiKey' => 'example', 'logLevel' => 'INFO')
    end
  end

  context 'with externally managed packages' do
    platform 'ubuntu', '24.04'

    recipe do
      mongodb_agent 'monitoring' do
        manage_package false
        api_key 'example'
      end

      mongodb_agent 'backup' do
        manage_package false
        action :delete
      end
    end

    it { is_expected.not_to install_dpkg_package('mongodb-mms-monitoring-agent') }
    it { is_expected.not_to install_package('logrotate') }
    it { is_expected.to start_service('mongodb-mms-monitoring-agent') }
    it { is_expected.not_to remove_package('mongodb-mms-backup-agent') }
    it { is_expected.to delete_file('/etc/mongodb-mms/backup-agent.config').with(sensitive: true, backup: false) }
  end

  context 'with multiline settings' do
    platform 'ubuntu', '24.04'

    recipe do
      mongodb_agent 'monitoring' do
        config(logLevel: "INFO\nextra=true")
      end
    end

    it { expect { chef_run }.to raise_error(ArgumentError, /single-line/) }
  end

  context 'when removing a cached package' do
    platform 'ubuntu', '24.04'

    recipe do
      mongodb_agent 'monitoring' do
        package_url 'https://packages.example.org/monitor.deb?version=1'
        action :delete
      end
    end

    it { is_expected.to delete_file(%r{/mongodb-mms-monitoring-agent/monitor\.deb$}) }
  end
end
