# nix-graylog

Nix flake packaging the [Graylog](https://www.graylog.org/) self-managed log
stack: the **Open** server, the **Enterprise** binaries, the **DataNode**
(OpenSearch manager), the **Forwarder**, the **Sidecar** and the new
**Collector**, as packages plus NixOS service modules.

Repo: <https://github.com/robertjakub/nix-graylog> — flake-ref
`github:robertjakub/nix-graylog`.

| Output | Upstream | Versions |
| --- | --- | --- |
| `graylog_63` / `graylog_70` / `graylog_71` / `graylog_72` | [graylog2-server](https://github.com/Graylog2/graylog2-server) | 6.3.15 / 7.0.16 / 7.1.12 / 7.2.2 |
| `graylog-datanode_63` / `_70` / `_71` / `_72` | [Graylog DataNode](https://www.graylog.org/) | 6.3.15 / 7.0.16 / 7.1.12 / 7.2.2 |
| `graylog-enterprise_63` / `_70` / `_71` / `_72` | Graylog Enterprise | 6.3.15 / 7.0.16 / 7.1.12 / 7.2.2 |
| `graylog-forwarder_7` | [graylog-forwarder](https://go2docs.graylog.org/current/getting_in_log_data/forwarder/forwarder.html) | 7.8 |
| `graylog-sidecar` | [collector-sidecar](https://github.com/Graylog2/collector-sidecar) | 1.5.6 |
| `graylog-collector` | [collector](https://github.com/Graylog2/collector) | 0.6.0 |

Unversioned aliases (`graylog`, `graylog-datanode`, `graylog-enterprise`,
`graylog-forwarder`) track the newest revision of each component, and
`default` is the plain `graylog` server.

## Using the flake

Try the binaries straight from the flake, no install:

```console
nix run github:robertjakub/nix-graylog                      # Graylog Open server
nix run github:robertjakub/nix-graylog#graylog-enterprise   # Enterprise server
nix run github:robertjakub/nix-graylog#graylog-sidecar      # sidecar agent
```

### In your own flake

Add the input, import the modules, flip `enable` on what you need:

```nix
{
  inputs.graylog.url = "github:robertjakub/nix-graylog";

  outputs = { self, nixpkgs, graylog, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        graylog.nixosModules.default   # all five services + the deprecation shim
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

Import individual modules instead (`graylog.nixosModules.graylog-datanode`,
`graylog.nixosModules.graylog-sidecar`, ...) when you only want one service,
and/or add the overlay to address the packages as plain `pkgs.graylog*`:

```nix
nixpkgs.overlays = [ graylog.overlays.default ];
```

The [Packages](#packages) and [NixOS modules](#nixos-modules) sections below
show the per-service options; they consume `inputs.graylog.*` directly, which
also works without the overlay.

## Plugins

Server plugins are jar-only packages that fold into the server's `plugin/`
directory via the module's `plugins` option:

```console
nix build .#graylog-plugins   # combined env with all packaged plugins
```

```nix
services.graylog = {
  enable = true;
  plugins = [ inputs.graylog.packages.${pkgs.system}.graylog-plugins ];
};
```

With the flake's overlay the individual plugins live in the
`graylogPlugins` scope, mirroring nixpkgs:

```nix
{ pkgs, ... }: {
  services.graylog.plugins = with pkgs.graylogPlugins; [
    output-syslog
    correlation-count
    logging-alert
    alert-wizard
    telegram-alert
    dnstap
    gcp-pubsub
    teams
  ];
}
```

| Plugin | Version | Upstream | Target Graylog |
| --- | --- | --- | --- |
| `output-syslog` | 6.3.5 | wizecore | 6.x API |
| `correlation-count` | 7.1.2 | airbus-cyber | 7.1 (current release line) |
| `logging-alert` | 7.1.3 | airbus-cyber | 7.1 (current release line) |
| `alert-wizard` | 7.1.2 | airbus-cyber | 7.1 (current release line) |
| `dnstap` | 1.3.0 | alxan0 | tested 7.1 / 7.2 |
| `telegram-alert` | 2.5.0 | irgendwr | 6 (7.x unverified upstream) |
| `gcp-pubsub` | 1.2.0 | emkds1729 | 6.1.5 |
| `teams` | 2.1.0 | hidapple | ≥3.1.3, built with Java 17 |

Upstreams tag releases by target Graylog version where applicable, so check
the plugin's version matches the server line you deploy. Adding one is a
~15-line file in `nix/pkgs/graylog-plugins/plugins/` — the scope
auto-discovers it.

Platforms: `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`. The Open
server, the Enterprise server and the Go collectors build everywhere; the
DataNode distribution ships Linux-only binaries. The 6.3 line runs on
OpenJDK 17, 7.x on OpenJDK 21 — wired per package automatically.

`x86_64-darwin` is excluded, not unsupported: nixpkgs 26.11 dropped the
platform, so this flake neither tests nor exposes it — but everything except
the DataNode is platform-independent Java or Go, so re-adding `x86_64-darwin`
to the `systems` list in `flake.nix` should work for the servers and
collectors on an Intel Mac. That is untested territory; nothing here depends
on it being absent.

Graylog's components are SSPL-licensed (nixpkgs-classified unfree): the
flake instantiates its own nixpkgs with `allowUnfree` for its package set,
so building from this flake works without extra user config.

Enterprise's bundled report renderers (`chromedriver_*`,
`headless_shell_*`) are Linux ELF binaries built against a foreign
chromium, so every package swaps them for nixpkgs' own `chromedriver` +
`chromium --headless` (a version-matched pair, kept current by nixpkgs)
under the same names — PDF report rendering works on all platforms.

## Packages

From the flake root:

```console
nix build .#graylog            # Open server;          binary: result/bin/graylogctl
nix build .#graylog-datanode   # DataNode;             binary: result/bin/graylog-datanode
nix build .#graylog-enterprise # Enterprise binaries
nix build .#graylog-sidecar    # sidecar agent;        binary: result/bin/graylog-sidecar
nix build .#filebeat           # Elastic Beats 9.x:    filebeat, metricbeat, auditbeat, heartbeat, packetbeat
nix build .#graylog_71         # pin an older server revision
```

or, from another flake:

```nix
{
  inputs.graylog.url = "github:robertjakub/nix-graylog";

  environment.systemPackages = [
    inputs.graylog.packages.${pkgs.system}.graylog
    inputs.graylog.packages.${pkgs.system}.graylog-sidecar
  ];
}
```

or through the overlay, as plain `pkgs.graylog*`:

```nix
{
  nixpkgs.overlays = [ inputs.graylog.overlays.default ];
  environment.systemPackages = [ pkgs.graylog pkgs.graylog-sidecar ];
}
```

Server plugins are a build-time argument — the package folds them into its
`plugin/` directory:

```nix
graylog.override { plugins = [ pkgs.graylog-output-syslog ]; }
```

## NixOS modules

Import everything and flip `enable` on what you need (each module stays
inert otherwise):

```nix
imports = [ inputs.graylog.nixosModules.default ];
```

or pick individual ones: `nixosModules.graylog`,
`nixosModules.graylog-datanode`, `nixosModules.graylog-forwarder`,
`nixosModules.graylog-sidecar`, `nixosModules.graylog-collector`,
`nixosModules.graylog-deprecation`.

The `graylog` module disables the stock `services/logging/graylog.nix` from
nixpkgs, which defines the same options — importing both would clash.

### Deprecating the nixpkgs legacy

nixpkgs-unstable still ships stale Graylog attrs (`graylog-6_0`,
`graylog-6_1`, `graylog`, the `graylogPlugins` scope) and the stock
`services.graylog` module. To make those references fail loudly on hosts
you control instead of silently using the ancient packages, import the
deprecation shim:

```nix
imports = [ inputs.graylog.nixosModules.graylog-deprecation ];
```

(it is also included in `nixosModules.default`). What a host gets:

| Reference on the host | Result |
| --- | --- |
| nixpkgs' `graylog-6_0` / `graylog-6_1` / `graylog` / `graylogPlugins` | eval error pointing at this flake |
| stock `services.graylog.enable = true` with the default package | eval error pointing at this flake |
| stock `services.graylog.enable = true` with a custom package | eval warning |
| this flake's packages, modules, overlay or `services.graylog` | unaffected |

The stock module's default package is one of the deprecated attrs, so a
host still running nixpkgs' default `services.graylog` fails during eval
with a pointer to this flake; with a custom package they get the warning
instead, while this flake's own `services.graylog` (from
`nixosModules.graylog`) keeps working. If you combine the shim with the
flake's overlay, import it before the overlay so the flake's attrs win.

All five share the same ergonomics: declarative `settings` rendered to a
store config, secrets through systemd `LoadCredential` (never in the unit
file, never in the store), a shared `graylog` user by default, and state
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
  enableLocalMongoDB = true;  # or point credentials.mongodbUriFile at your cluster
  plugins = [ ];              # folded into the package's plugin dir
};
```

`settings` is the full [Graylog server.conf
reference](https://go2docs.graylog.org/current/setting_up_graylog/server_configuration_settings_reference.htm)
as freeform attrs; `credentials.*` are the secrets that must not be in the
store — they reach the unit as systemd credentials. `mutablePlugins` switches
`plugin_dir` to a writable directory symlinked from the package on start.

### `services.graylog-datanode`

```nix
services.graylog-datanode = {
  enable = true;
  credentials = {
    passwordSecretFile = ...;
    rootPasswordSha2File = ...;
    mongodbUriFile = ...;
  };
};
```

The module renders `datanode.conf` and `override.conf` into
`/etc/graylog/datanode/` and lays out OpenSearch data/config/logs under
`/var/lib/graylog-datanode/opensearch/`. The bundled OpenSearch ships inside
the DataNode tarball and is wrapped separately
(`opensearchVersion` in the package call).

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
  collectors = [ pkgs.graylog-collector pkgs.filebeat ];  # binaries the sidecar may run
};
```

`settings` is YAML (`formats.yaml`); `server_api_token` and
`collector_binaries_accesslist` are derived from `credentials.apiTokenFile`
and `collectors` automatically.

### `services.graylog-collector`

```nix
services.graylog-collector = {
  enable = true;
  enrollmentEndpoint = "https://graylog.example.com";
  enrollmentTokenFile = config.sops.secrets."graylog/enrollment-token".path;
};
```

## Secrets and hardening

Secrets never appear in unit files: `*File` options are loaded through
systemd `LoadCredential` and read from `$CREDENTIALS_DIRECTORY` by the unit
scripts. sops-nix/agenix slot right in
(`passwordSecretFile = config.sops.secrets.x.path;`). Units run as the
`graylog` system user (override with `user`) with `StateDirectory` under
`/var/lib`.

## Updating

One command keeps every pinned version and hash current:

```console
nix run .#update -- --check   # drift report, touches nothing
nix run .#update              # apply updates, then rebuild what changed
```

How each family is discovered and what gets bumped:

| Family | Version discovery | Bumped fields |
| --- | --- | --- |
| `graylog_63`–`_72` (Open) | [Maven Central](https://repo1.maven.org/maven2/org/graylog2/graylog2-server/) metadata (every point release) | `version`, tarball hash |
| `graylog-enterprise_*` | lockstep with the Open line; tarball HEAD-probed before bumping | `version`, tarball hash |
| `graylog-datanode_*` | lockstep with the Open line; both arch tarballs probed | `version`, `opensearchVersion` (read from the tarball), both arch hashes |
| `graylog-sidecar`, `graylog-collector` | GitHub releases API | `version`, `gitRev`, source hash, `vendorHash` (automatic build-fix loop) |
| `filebeat` et al. (Beats 9.x) | GitHub releases API, 9.x line only | `version`, source hash, `vendorHash` (automatic build-fix loop, shared by the suite) |
| `graylog-forwarder_7` | no public index — bump explicitly | `version`, tarball hash |

Scope the run to one family or revision line:

```console
nix run .#update -- --only datanode --line 71
nix run .#update -- --forwarder-version 7.9
```

Plugin jars are deliberately not auto-updated: their upstreams tag releases by
target *server* version, so "latest" is meaningless there — bump
`nix/pkgs/graylog-plugins/plugins/*.nix` by hand.

After the run, review the diff and finish with `nix flake check`.

Updating by hand, if you prefer: the tarball URLs are
`https://packages.graylog2.org/releases/graylog/graylog-<v>.tgz`
(`.../graylog-enterprise-<v>.tgz`) and
`https://downloads.graylog.org/releases/graylog-datanode/graylog-datanode-<v>-<arch>.tgz`.
Hash them with `nix store prefetch-file --hash-type sha256 <url>` — for the
DataNode, grab both `linux-x64` and `linux-aarch64`, and read the bundled
OpenSearch version from the listing (`tar tzf ... | grep 'dist/opensearch'`).

## Checks

```console
nix flake check
```

Builds every package for the current system (DataNode cells
only on Linux) and evaluates all six NixOS modules — the module checks are
eval-only `nixosSystem` forces, so they stay cheap and pass on any host.

## Formatting

```console
nix fmt
```

Formatting is enforced: the `fmt` check fails `nix flake check` whenever any
`.nix` file drifts. `nix develop` ships the maintainer tooling (alejandra,
shellcheck for `nix/update.sh`, jq, curl, nix-update).
