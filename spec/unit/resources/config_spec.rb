# frozen_string_literal: true

require 'spec_helper'

describe 'mongodb_config' do
  step_into :mongodb_config
  platform 'ubuntu', '24.04'

  recipe do
    mongodb_config 'mongod' do
      config(
        'net' => {
          'port' => 27_018,
        }
      )
    end
  end

  it { is_expected.to create_directory('/var/log/mongodb') }
  it { is_expected.to create_directory('/var/lib/mongodb') }
  it { is_expected.to create_file('/etc/mongod.conf') }
  it { is_expected.to render_file('/etc/mongod.conf').with_content(/port: 27018/) }

  it 'limits access to the local interface and daemon group' do
    expect(chef_run).to create_file('/etc/mongod.conf').with(owner: 'root', group: 'mongodb', mode: '0640', sensitive: true, backup: false)
    expect(YAML.safe_load(chef_run.file('/etc/mongod.conf').content).dig('net', 'bindIp')).to eq('127.0.0.1')
  end

  context 'with custom logging and networking' do
    recipe do
      mongodb_config 'mongod' do
        bind_ip '10.1.2.3'
        user 'custom-user'
        group 'custom-group'
        log_path '/var/log/custom.log'
        config('systemLog' => { 'path' => '/old/path.log' })
      end
    end

    it 'writes explicit paths without taking ownership of a shared log directory' do
      settings = YAML.safe_load(chef_run.file('/etc/mongod.conf').content)
      expect(settings.dig('systemLog', 'path')).to eq('/var/log/custom.log')
      expect(settings.dig('net', 'bindIp')).to eq('10.1.2.3')
      expect(chef_run).not_to create_directory('/var/log')
      expect(chef_run).to create_file_if_missing('/var/log/custom.log').with(owner: 'custom-user', group: 'custom-group', mode: '0640', backup: false)
      expect(chef_run).not_to create_file('/var/log/custom.log')
    end

    it 'leaves a symlink at the log path alone' do
      allow(File).to receive(:symlink?).and_call_original
      allow(File).to receive(:symlink?).with('/var/log/custom.log').and_return(true)
      expect(chef_run).not_to create_file_if_missing('/var/log/custom.log')
    end
  end

  context 'when using syslog' do
    recipe do
      mongodb_config 'mongod' do
        config('systemLog' => { 'destination' => 'syslog', 'path' => nil })
      end
    end

    it 'skips file logging resources' do
      expect(chef_run).not_to create_directory('/var/log/mongodb')
      expect(chef_run).not_to create_file_if_missing('/var/log/mongodb/mongod.log')
    end
  end

  context 'when deleting with an external key' do
    recipe do
      mongodb_config 'mongod' do
        key_file_path '/etc/managed-elsewhere'
        action :delete
      end
    end

    it { is_expected.to delete_file('/etc/mongod.conf').with(sensitive: true, backup: false) }
    it { is_expected.not_to delete_file('/etc/managed-elsewhere') }
    it { is_expected.not_to delete_directory('/var/lib/mongodb') }
  end

  context 'when deleting a managed key' do
    recipe do
      mongodb_config 'mongod' do
        key_file_path '/etc/example-key'
        key_file_content 'synthetic'
        action :delete
      end
    end

    it { is_expected.to delete_file('/etc/example-key').with(sensitive: true, backup: false) }
  end

  context 'when a key destination is missing' do
    recipe do
      mongodb_config 'mongod' do
        key_file_content 'synthetic'
      end
    end

    it { expect { chef_run }.to raise_error(ArgumentError, /key_file_path/) }
  end
end
