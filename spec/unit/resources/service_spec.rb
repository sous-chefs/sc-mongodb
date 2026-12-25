# frozen_string_literal: true

require 'spec_helper'

describe 'mongodb_service' do
  step_into :mongodb_service
  platform 'ubuntu', '24.04'

  recipe do
    mongodb_service 'mongod'
  end

  it { is_expected.to create_systemd_unit('mongod.service') }
  it { is_expected.to enable_systemd_unit('mongod.service') }
  it { is_expected.to start_systemd_unit('mongod.service') }

  def settings_for(name)
    unit = chef_run.resource_collection.to_a.find do |resource|
      resource.resource_name == :systemd_unit && resource.name == name && resource.action.include?(:create)
    end
    unit.content.fetch(:Service)
  end

  it 'preserves the default server command and timing' do
    settings = settings_for('mongod.service')
    expect(settings).to include(ExecStart: '/usr/bin/mongod --config /etc/mongod.conf', Restart: 'on-failure')
    expect(settings.keys & %i(RestartSec TimeoutStopSec EnvironmentFile)).to be_empty
  end

  context 'with a custom router binary and shutdown budget' do
    recipe do
      mongodb_service 'router' do
        mongodb_type 'mongos'
        binary_path '/opt/mongo/bin/mongos'
        environment_file '/etc/default/router'
        restart_policy 'always'
        restart_delay 0
        stop_timeout 180
      end
    end

    it 'configures the router unit' do
      expect(settings_for('router.service')).to include(
        ExecStart: '/opt/mongo/bin/mongos --config /etc/mongos.conf',
        EnvironmentFile: '/etc/default/router',
        Restart: 'always',
        RestartSec: 0,
        TimeoutStopSec: 180
      )
    end
  end

  context 'when configured via the instance resource' do
    step_into :mongodb_instance

    recipe do
      mongodb_instance 'tenant' do
        install false
        binary_path '/opt/mongo/bin/mongod'
        environment_file '/etc/default/tenant'
        restart_policy 'on-abort'
        restart_delay 5
        stop_timeout 120
      end
    end

    it 'passes all service options through' do
      expect(chef_run).to create_mongodb_service('tenant').with(
        binary_path: '/opt/mongo/bin/mongod',
        environment_file: '/etc/default/tenant',
        restart_policy: 'on-abort',
        restart_delay: 5,
        stop_timeout: 120
      )
    end
  end

  {
    binary_path: '/usr/bin/mongod --extra',
    environment_file: 'relative.env',
    restart_policy: 'sometimes',
    restart_delay: -1,
    stop_timeout: 0,
  }.each do |property, value|
    context "with invalid #{property}" do
      recipe do
        mongodb_service 'mongod' do
          public_send(property, value)
        end
      end

      it { expect { chef_run }.to raise_error(Chef::Exceptions::ValidationFailed) }
    end
  end
end
