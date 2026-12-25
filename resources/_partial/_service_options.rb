# frozen_string_literal: true

property :binary_path, String, regex: %r{\A/[\w./+-]+\z}
property :environment_file, String, regex: %r{\A/[\w./+-]+\z}
property :restart_policy, String, equal_to: %w(no on-success on-failure on-abnormal on-abort on-watchdog always), default: 'on-failure'
property :restart_delay, Integer, callbacks: { 'must be non-negative' => ->(value) { value >= 0 } }
property :stop_timeout, Integer, callbacks: { 'must be positive' => ->(value) { value > 0 } }
