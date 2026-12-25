# mongodb_service

Creates and manages a systemd unit for MongoDB.

## Actions

| Action     | Description                                           |
| ---------- | ----------------------------------------------------- |
| `:create`  | Creates the unit and runs configured service actions. |
| `:delete`  | Stops, disables, and deletes the unit.                |
| `:start`   | Starts the unit.                                      |
| `:stop`    | Stops the unit.                                       |
| `:restart` | Restarts the unit.                                    |

## Properties

| Property          | Type            | Default                     | Description                           |
| ----------------- | --------------- | --------------------------- | ------------------------------------- |
| `service_name`    | String          | name                        | Systemd unit name without `.service`. |
| `mongodb_type`    | String          | `'mongod'`                  | Binary to run, `mongod` or `mongos`.  |
| `config_path`     | String          | type default                | Config file path.                     |
| `user`            | String, nil     | platform default            | Service user.                         |
| `group`           | String, nil     | platform default            | Service group.                        |
| `unit_after`      | Array           | `['network-online.target']` | Systemd `After=` targets.             |
| `unit_wants`      | Array           | `['network-online.target']` | Systemd `Wants=` targets.             |
| `limit_nofile`    | Integer, String | `64000`                     | `LimitNOFILE`.                        |
| `limit_nproc`     | Integer, String | `32000`                     | `LimitNPROC`.                         |
| `service_actions` | Array           | `[:enable, :start]`         | Actions applied after unit creation.  |

## Service options

Both `mongodb_service` and `mongodb_instance` accept these options.

* `binary_path` selects an absolute executable path instead of `/usr/bin/mongod` or `/usr/bin/mongos`.
* `environment_file` loads a required systemd environment file. Manage that file separately and keep credentials out of environment variables.
* `restart_policy` selects the systemd restart policy. The default remains `on-failure`.
* `restart_delay` sets the seconds before restarting. Zero is allowed.
* `stop_timeout` gives the process a positive number of seconds to finish shutting down.

The delay and timeout use systemd defaults when omitted. Paths must be absolute and cannot contain whitespace.

## Example

```ruby
mongodb_service 'mongod' do
  config_path '/etc/mongod.conf'
  binary_path '/opt/mongodb/bin/mongod'
  environment_file '/etc/default/mongod'
  restart_policy 'on-failure'
  restart_delay 10
  stop_timeout 180
end
```
