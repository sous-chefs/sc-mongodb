# mongodb_agent

Installs and configures MongoDB Cloud Manager/Ops Manager agents.

## Actions

| Action    | Description                                                                    |
| --------- | ------------------------------------------------------------------------------ |
| `:create` | Downloads, installs, configures, and applies `service_actions` to the agent.   |
| `:delete` | Stops, disables, removes package, and deletes config/cache file.               |

## Properties

| Property          | Type        | Default             | Description                              |
| ----------------- | ----------- | ------------------- | ---------------------------------------- |
| `type`            | String      | name                | `automation`, `backup`, or `monitoring`. |
| `api_key`         | String, nil | `nil`               | Sensitive MMS API key.                   |
| `config`          | Hash        | `{}`                | Agent config overrides.                  |
| `group`           | String, nil | type default        | Config file group.                       |
| `package_url`     | String, nil | platform default    | Agent package URL.                       |
| `service_actions` | Array       | `[:enable, :start]` | Service actions applied after install.   |
| `user`            | String, nil | type default        | Config file owner.                       |

## Package management

Set `package_checksum` to the 64-character SHA-256 digest of a pinned agent package. URL query strings are excluded from the cache filename. The cache directory is private to each agent type. Old packages at the root of the Chef cache are left untouched. Downloads and configuration files suppress diffs and backups.

Set `manage_package false` for a preinstalled agent. This skips downloads, logrotate installation, package removal and cache cleanup. The resource continues to manage agent settings and the service. Use the same setting on deletion.

Configuration overrides accept string or symbol keys. Each setting must fit on one line. Override `mmsApiKey` through the configuration hash or use `api_key` directly.

## Example

```ruby
mongodb_agent 'monitoring' do
  api_key 'api-key'
end
```
