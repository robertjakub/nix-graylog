{ self }:
{ config
, lib
, pkgs
, ...
}:
let
  libFile = import ./lib.nix;
  cfg = config.services.graylog-sidecar;

  # audit caps for journal/filebeat-style collectors
  capabilities = [
    "CAP_AUDIT_CONTROL"
    "CAP_AUDIT_READ"
    "CAP_FOWNER"
  ];
  yaml-format = pkgs.formats.yaml { };
  settings-yaml = yaml-format.generate "graylog-sidecar.yml" (
    lib.filterAttrs (_: v: v != null) cfg.settings
  );
in
{
  options.services.graylog-sidecar = {
    enable = lib.mkEnableOption "Graylog Sidecar, a collector management daemon";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.sidecar;
      defaultText = lib.literalExpression "sidecar";
      description = "The graylog-sidecar package to run.";
    };

    collectors = lib.mkOption {
      type = with lib.types; listOf package;
      default = [ ];
      description = "The list of collector packages that the Sidecar is authorized to execute.";
    };

    settings = lib.mkOption {
      default = { };
      type = lib.types.submodule {
        freeformType = yaml-format.type;
        options = {
          server_url = lib.mkOption {
            type = lib.types.str;
            description = "Specifies the Graylog API endpoint URL.";
            example = "https://<graylogserver>/api/";
          };

          node_id = lib.mkOption {
            type = lib.types.str;
            default = "file:/var/lib/graylog-sidecar/node-id";
            description = "Path of the file containing the unique identifier assigned to the Sidecar.";
          };

          node_name = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Unique name of this Sidecar node; if null, the Sidecar uses the machine's hostname.";
          };

          update_interval = lib.mkOption {
            type = lib.types.int;
            default = 10;
            description = "Interval in seconds between keep-alive and configuration update requests to the Graylog server.";
          };

          tags = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            example = [
              "application"
              "database"
            ];
            description = "Tags used to assign collector configurations to this Sidecar.";
          };

          log_path = lib.mkOption {
            type = lib.types.str;
            default = "/var/lib/graylog-sidecar/logs";
            description = "The directory where the Sidecar stores its own log files.";
          };

          list_log_files = lib.mkOption {
            type = with lib.types; listOf str;
            default = [ "/var/log" ];
            description = "Log file paths displayed in the Graylog interface.";
          };

          tls_skip_verify = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether TLS certificate validation should be skipped.";
          };

          cache_path = lib.mkOption {
            type = lib.types.str;
            default = "/var/lib/graylog-sidecar/cache";
            description = "The directory where the Sidecar stores runtime cache data.";
          };
        };
      };
      description = ''
        Configuration for Graylog Sidecar, as a structured Nix attribute set,
        written to graylog-sidecar.yml.

        The API token is injected automatically via systemd credentials and
        referenced as ''${API_TOKEN} in the generated file.

        For a complete list of available options, see:
        https://go2docs.graylog.org/current/getting_in_log_data/sidecar_configuration_options.html
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "graylog";
      description = "User account under which graylog-sidecar runs.";
    };

    credentials = {
      apiTokenFile = lib.mkOption {
        type = lib.types.path;
        description = ''
          Path to a file that contains the API Token for authenticating with the Graylog Server.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (libFile.mkUserConfig {
        inherit lib cfg;
        extraGroups = [ "systemd-journal" ];
      })

      {
        services.graylog-sidecar.settings.server_api_token = "\${API_TOKEN}";
        services.graylog-sidecar.settings.collector_binaries_accesslist = (
          map (x: "${lib.getExe x}") cfg.collectors
        );

        environment.systemPackages = cfg.collectors;

        systemd.services.graylog-sidecar = {
          description = "Graylog Sidecar";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          startLimitIntervalSec = 60;
          startLimitBurst = 3;
          serviceConfig = {
            LoadCredential = [ "apiToken:${cfg.credentials.apiTokenFile}" ];
            StateDirectory = "graylog-sidecar";
            AmbientCapabilities = capabilities;
            User = cfg.user;
            LimitCORE = 0;
            KillSignal = "SIGINT";
            TimeoutStopSec = "30s";
            Restart = "on-failure";
            RestartSec = "10s";
          }
          // (libFile.hardening {
            inherit lib;
            # collectors may need /dev/kmsg (journalbeat et al.)
            privateDevices = false;
            caps = capabilities;
          });
          script = ''
            set -eou pipefail
            shopt -s inherit_errexit

            API_TOKEN="$(<"$CREDENTIALS_DIRECTORY/apiToken")" \
            ${cfg.package}/bin/graylog-sidecar -c ${settings-yaml}
          '';
        };
      }
    ]
  );
}
