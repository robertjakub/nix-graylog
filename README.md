# nix-graylog

Nix flake packaging the [Graylog](https://www.graylog.org/) log stack: the
Open server, the Enterprise server, the DataNode (OpenSearch manager), the
Forwarder, the Sidecar, the Collector and the Elastic Beats 9.x collectors,
plus NixOS service modules.

Repo: <https://github.com/robertjakub/nix-graylog> (flake ref
`github:robertjakub/nix-graylog`).

## Versions

| Package | Upstream | 6.3 | 7.0 | 7.1 | 7.2 |
| --- | --- | --- | --- | --- | --- |
| `server_*` | [graylog2-server](https://github.com/Graylog2/graylog2-server) | 6.3.15 | 7.0.16 | 7.1.13 | 7.2.3 |
| `enterprise_*` | Graylog Enterprise | 6.3.15 | 7.0.16 | 7.1.13 | 7.2.3 |
| `datanode_*` | [Graylog DataNode](https://www.graylog.org/) | 6.3.15 | 7.0.16 | 7.1.13 | 7.2.3 |
| `datanode_*` OpenSearch | bundled | 2.15.0 | 2.19.3 | 2.19.5 | 2.19.6 |

| Package | Upstream | Version |
| --- | --- | --- |
| `forwarder_7` | [graylog-forwarder](https://go2docs.graylog.org/current/getting_in_log_data/forwarder/forwarder.html) | 7.10 |
| `sidecar` | [collector-sidecar](https://github.com/Graylog2/collector-sidecar) | 1.5.6 |
| `collector` | [collector](https://github.com/Graylog2/collector) | 0.6.0 |
| `filebeat_9`, `metricbeat_9`, `auditbeat_9`, `heartbeat_9`, `packetbeat_9` | [Elastic Beats](https://github.com/elastic/beats) | 9.6.0 |

Elastic Beats 9.6.0 requires Go 1.27.4 or newer. The flake's nixpkgs input must
therefore be at least `a349d4b3ce421fa2a68b233bf13609665ebf0884` (2026-12-09),
which ships Go 1.27.4; older pins (such as the previous `2c423e03`, Go 1.27.0)
fail to build `filebeat_9` with `go.mod requires go >= 1.27.4`.

Unversioned aliases track the newest line: `server` and `default` are
`server_72`, `enterprise` is `enterprise_72`, `datanode` is `datanode_72`,
`forwarder` is `forwarder_7`, and `filebeat`, `metricbeat`, `auditbeat`,
`heartbeat`, `packetbeat` point at the `_9` builds.

Systems: `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`. The DataNode
ships Linux-only binaries, so it is only exposed on Linux. The Open server,
Enterprise server and Go collectors build on all three.

Graylog's components are SSPL-licensed (nixpkgs-classified unfree). The flake
instantiates its own nixpkgs with `allowUnfree`, so building from it needs no
extra configuration.

Enterprise's bundled report renderers (`chromedriver_*`, `headless_shell_*`)
are Linux ELF binaries built against a foreign chromium. Every package swaps
them for nixpkgs' own `chromedriver` and `chromium --headless`, under the same
names, so PDF report rendering works on all platforms.

## Using the flake

Run the binaries without installing:

```console
nix run github:robertjakub/nix-graylog                      # Graylog Open server
nix run github:robertjakub/nix-graylog#graylog-enterprise   # Enterprise server
nix run github:robertjakub/nix-graylog#graylog-sidecar      # sidecar agent
```

Apps: `graylog`, `graylog-enterprise`, `graylog-forwarder`, `graylog-sidecar`,
`graylog-collector`, `graylog-datanode` (Linux), `filebeat`, `metricbeat`,
`auditbeat`, `heartbeat`, `packetbeat`, and `update` (see [Updating](#updating)).

### In your own flake

```nix
{
  inputs.graylog.url = "github:robertjakub/nix-graylog";

  outputs = { self, nixpkgs, graylog, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        graylog.nixosModules.default   # all services + the deprecation shim
        {
          services.graylog = {
            enable = true;
            settings.http_bind_address = "127.0.0.1:9000";
            credentials = {
              passwordSecretFile = "/run/keys/password_secret";
              rootPasswordSha2File = "/run/keys/root_sha2";
              mongodbUriFile = "/run/keys/mongodb_uri";
            };
          };
        }
      ];
    };
  };
}
```

To import single services instead, use `graylog.nixosModules.graylog`,
`graylog-datanode`, `graylog-forwarder`, `graylog-sidecar`, `graylog-collector`
or `graylog-deprecation`.

### Overlay

The overlay adds one namespace, `pkgs.graylog`, containing the same attributes
as `packages.<system>`:

```nix
{
  nixpkgs.overlays = [ inputs.graylog.overlays.default ];
  environment.systemPackages = [ pkgs.graylog.server pkgs.graylog.sidecar ];
}
```

Server plugins are reached through `pkgs.graylog.plugins`, for example
`pkgs.graylog.plugins.output-syslog`.

## Packages

From a checkout of this repo:

```console
nix build .#server_71       # pin an older Open server line
nix build .#server          # newest Open server; binary: result/bin/graylogctl
nix build .#enterprise      # Enterprise; binary: result/bin/graylogctl
nix build .#datanode        # DataNode (Linux); binary: result/bin/graylog-datanode
nix build .#sidecar         # sidecar; binary: result/bin/graylog-sidecar
nix build .#filebeat        # Elastic Beats 9.x (also metricbeat, auditbeat, ...)
```

From another flake, the same attributes are available under
`inputs.graylog.packages.${pkgs.system}`, or through the overlay as
`pkgs.graylog.<name>`.

## Plugins

Server plugins are jar-only packages. They fold into the server's `plugin/`
directory through the module's `plugins` option, or through the `plugins`
argument of the server package.

Packaged plugins, under `pkgs.graylog.plugins.<name>`:

| Plugin | Version |
| --- | --- |
| `output-syslog` | 6.3.5 |
| `correlation-count` | 7.1.2 |
| `logging-alert` | 7.1.3 |
| `alert-wizard` | 7.1.2 |
| `dnstap` | 1.3.0 |
| `telegram-alert` | 2.5.0 |
| `gcp-pubsub` | 1.2.0 |
| `teams` | 2.1.0 |

```nix
services.graylog = {
  enable = true;
  plugins = with pkgs.graylog.plugins; [ output-syslog correlation-count ];
};
```

To build every plugin in one env, use `nix build .#plugins-env`. To attach
plugins to a custom server build, use
`pkgs.graylog.server.override { plugins = [ pkgs.graylog.plugins.output-syslog ]; }`.

Make sure the plugin's version matches the server line you deploy. Adding a
plugin means adding one file under `nix/pkgs/plugins/plugins/`; the scope picks
it up automatically.

## NixOS modules

Import everything and enable what you need. Each module stays inert otherwise:

```nix
imports = [ inputs.graylog.nixosModules.default ];
```

Modules: `graylog`, `graylog-datanode`, `graylog-forwarder`,
`graylog-sidecar`, `graylog-collector`, `graylog-deprecation`, and `default`
(all of the above).

The `graylog` module disables nixpkgs' stock `services/logging/graylog.nix`,
which defines the same options. Importing both would clash.

Every service shares the same conventions: declarative `settings`, secrets
under `credentials.*` (read from file and passed to the unit through systemd
`LoadCredential`, never written to the store or the unit file), and state
under `/var/lib/<service>`.

### `services.graylog`

```nix
services.graylog = {
  enable = true;
  settings = {
    http_bind_address = "127.0.0.1:9000";
    elasticsearch_hosts = [ "http://127.0.0.1:9200" ];
  };
  credentials = {
    passwordSecretFile = config.sops.secrets."graylog/password-secret".path;
    rootPasswordSha2File = config.sops.secrets."graylog/root-sha2".path;
    mongodbUriFile = config.sops.secrets."graylog/mongodb-uri".path;
  };
  enableLocalMongoDB = true;   # or point mongodbUriFile at your cluster
  plugins = [ ];
  mutablePlugins = false;      # true: plugin_dir becomes writable
};
```

Options also include `package`, `user` (default `graylog`) and `javaOptions`.

### `services.graylog-datanode`

```nix
services.graylog-datanode = {
  enable = true;
  credentials = {
    passwordSecretFile = config.sops.secrets."graylog/password-secret".path;
    rootPasswordSha2File = config.sops.secrets."graylog/root-sha2".path;
    mongodbUriFile = config.sops.secrets."graylog/mongodb-uri".path;
  };
};
```

The module writes `datanode.conf` under `/etc/graylog/datanode/` and keeps the
OpenSearch data, config and logs under `/var/lib/graylog-datanode/opensearch/`.

### `services.graylog-forwarder`

```nix
services.graylog-forwarder = {
  enable = true;
  settings.forwarder_server_hostname = "graylog.example.com";
  credentials.grpcApiTokenFile = config.sops.secrets."graylog/forwarder-token".path;
};
```

### `services.graylog-sidecar`

```nix
services.graylog-sidecar = {
  enable = true;
  settings.server_url = "https://graylog.example.com/api/";
  credentials.apiTokenFile = config.sops.secrets."graylog/sidecar-token".path;
  collectors = [ pkgs.graylog.collector pkgs.graylog.filebeat_9 ];  # binaries the sidecar may run
};
```

`settings` is rendered as YAML. The API token and the collector access list
are derived from `credentials.apiTokenFile` and `collectors`.

### `services.graylog-collector`

```nix
services.graylog-collector = {
  enable = true;
  enrollmentEndpoint = "https://graylog.example.com";
  credentials.enrollmentTokenFile = config.sops.secrets."graylog/enrollment-token".path;
};
```

### Deprecation shim

nixpkgs-unstable still ships stale Graylog attributes (`graylog-6_0`,
`graylog-6_1`, `graylog`, the `graylogPlugins` scope) and the stock
`services.graylog` module. The `graylog-deprecation` module makes those
references fail on hosts that import it (it is part of `nixosModules.default`):

| Reference on the host | Result |
| --- | --- |
| nixpkgs' `graylog-6_0` / `graylog-6_1` / `graylog` / `graylogPlugins` | evaluation error pointing at this flake |
| stock `services.graylog.enable = true` with the default package | evaluation error pointing at this flake |
| stock `services.graylog.enable = true` with a custom package | evaluation warning |
| this flake's packages, modules, overlay, or `nixosModules.graylog` | unaffected |

## Updating

```console
nix run .#update -- --check   # drift report, changes nothing
nix run .#update              # apply updates
```

Scope a run to one family, or to one revision line:

```console
nix run .#update -- --only datanode --line 71
nix run .#update -- --forwarder-version 7.9
```

`--only` takes `server`, `enterprise`, `datanode`, `forwarder`, `sidecar`,
`collector` or `beats`. `--line` takes `63`, `70`, `71` or `72`.

How each family is discovered:

| Family | Version source |
| --- | --- |
| `server_*` | Maven Central metadata for graylog2-server |
| `enterprise_*`, `datanode_*` | same version line as the Open server |
| `sidecar`, `collector` | GitHub releases |
| `beats` (9.x) | GitHub releases, 9.x only |
| `forwarder_7` | no public index; pass `--forwarder-version` |

Plugins are not updated automatically. Their upstreams tag releases by target
server version, so bump `nix/pkgs/plugins/plugins/*.nix` by hand.

Review the diff afterwards, then run `nix flake check`.

## Checks

```console
nix flake check
```

Builds the packages for the current system (DataNode only on Linux). It also
checks formatting, and evaluates the NixOS modules with `nixosSystem`. Those
module checks are eval-only, so they pass on any host. The deprecation shim is
checked on every system.

## Formatting

```console
nix fmt          # format the repo
nix fmt path/    # format a subset
```

The `fmt` check fails `nix flake check` if any `.nix` file drifts. The dev
shell (`nix develop`) provides nixpkgs-fmt, shellcheck (for `nix/apps/update.sh`),
jq, curl and nix-update.

## Layout

```
flake.nix          # wiring only
nix/pkgs/          # package set (default.nix), one directory per package
nix/modules/       # NixOS modules (default.nix), lib.nix shared helpers
nix/tests/         # checks, one file per module
nix/apps/          # apps (default.nix) and the update script
```
