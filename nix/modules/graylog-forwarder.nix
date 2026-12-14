{ self }:
{ config
, lib
, pkgs
, ...
}:
let
  libFile = import ./lib.nix;
  cfg = config.services.graylog-forwarder;

  settings-ini = libFile.mkConfFile {
    inherit pkgs;
    name = "graylog-forwarder.conf";
    settings = cfg.settings;
  };
in
{
  options.services.graylog-forwarder = {
    enable = lib.mkEnableOption "Graylog Forwarder, a standalone agent that sends log data to a Graylog cluster";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.forwarder;
      defaultText = lib.literalExpression "forwarder";
      description = "The graylog-forwarder package to run.";
    };

    settings = lib.mkOption {
      default = { };
      type = lib.types.submodule {
        freeformType = lib.types.anything;
        options = {
          node_id_file = lib.mkOption {
            type = lib.types.str;
            default = "/var/lib/graylog-forwarder/server/node-id";
            description = "Path of the file containing the graylog-forwarder node-id.";
          };
          data_dir = lib.mkOption {
            type = lib.types.str;
            default = "/var/lib/graylog-forwarder/data";
            description = "Directory used to store Graylog Forwarder state.";
          };
          forwarder_message_transmission_port = lib.mkOption {
            type = lib.types.port;
            default = 13301;
            description = "TCP port used for message transmission.";
          };
          forwarder_configuration_port = lib.mkOption {
            type = lib.types.port;
            default = 13302;
            description = "TCP port used for configuration updates.";
          };
          forwarder_grpc_enable_tls = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether the gRPC connection to the Graylog server uses TLS.";
          };
          forwarder_server_hostname = lib.mkOption {
            type = lib.types.str;
            example = "graylog.example.com";
            description = "Hostname of the Graylog server the Forwarder connects to.";
          };
        };
      };
      description = ''
        Configuration for Graylog Forwarder, as a structured Nix attribute set.

        If you specify settings here, they will be used as persistent configuration
        and Graylog Forwarder will retain the same configuration across restarts.

        For a complete list of available options, see:
        https://go2docs.graylog.org/current/getting_in_log_data/forwarder_configuration_options.html
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "graylog";
      description = "User account under which graylog-forwarder runs.";
    };

    credentials = {
      grpcApiTokenFile = lib.mkOption {
        type = lib.types.path;
        description = ''
          Path of the file containing the GRPC API Token.

          This token is REQUIRED and must be created in the Graylog web interface
          and copied into this configuration.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (libFile.mkUserConfig { inherit lib cfg; })

      {
        systemd.tmpfiles.rules = [
          "d '${dirOf cfg.settings.node_id_file}' 0700 ${cfg.user} - - -"
        ];

        systemd.services.graylog-forwarder = {
          description = "Graylog Forwarder";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          path = [
            pkgs.which
            pkgs.procps
          ];
          serviceConfig = {
            LoadCredential = [ "grpcApiToken:${cfg.credentials.grpcApiTokenFile}" ];
            User = cfg.user;
            StateDirectory = "graylog-forwarder";
            Restart = "on-failure";
            RestartSec = "10s";
          }
          // (libFile.hardening { inherit lib; });
          script = ''
            set -eou pipefail
            shopt -s inherit_errexit

            GRAYLOG_FORWARDER_GRPC_API_TOKEN="$(<"$CREDENTIALS_DIRECTORY/grpcApiToken")" \
            ${cfg.package}/bin/graylog-forwarder run -f ${settings-ini}
          '';
        };
      }
    ]
  );
}
