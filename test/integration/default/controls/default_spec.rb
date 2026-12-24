# frozen_string_literal: true

control 'sc-mongodb-default-01' do
  impact 1.0
  title 'MongoDB service and configuration are present'

  describe file('/etc/mongod.conf') do
    it { should exist }
    its('mode') { should cmp '0640' }
    its('content') { should match(/bindIp: 127\.0\.0\.1/) }
    its('content') { should match(%r{dbPath: "?/var/lib/(mongo|mongodb)"?}) }
  end

  describe systemd_service('mongod') do
    it { should be_installed }
    it { should be_enabled }
    it { should be_running }
  end
end
