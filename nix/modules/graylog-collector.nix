{ self }:
{ config
, lib
, pkgs
, ...
}:
let
  libFile = import ./lib.nix;
  cfg = config.services.graylog-collector;
in
{
  options.services.graylog-collector = {
    enable = lib.mkEnableOption "Graylog Collector, a lightweight log collector agent";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.collector;
      defaultText = lib.literalExpression "collector";
      description = "The graylog-collector package to run.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "graylog";
      description = "User account under which graylog-collector runs.";
    };

    enrollmentEndpoint = lib.mkOption {
      type = lib.types.str;
      example = "https://graylog";
      description = "Graylog server enrollment endpoint.";
    };

    credentials = {
      enrollmentTokenFile = lib.mkOption {
        type = lib.types.path;
        description = "Path to a file that contains the enrollment token.";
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
        systemd.services.graylog-collector = {
          description = "Graylog Collector";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          environment.GLC_SERVER__AUTH__ENROLLMENT_ENDPOINT = "${cfg.enrollmentEndpoint}";
          serviceConfig = {
            LoadCredential = [ "enrollmentToken:${cfg.credentials.enrollmentTokenFile}" ];
            User = cfg.user;
            StateDirectory = "graylog-collector";
            Restart = "on-failure";
            RestartSec = "10s";
          }
          // (libFile.hardening {
            inherit lib;
            # the collector backend may need /dev/kmsg for journal reads
            privateDevices = false;
          });
          script = ''
            set -eou pipefail
            shopt -s inherit_errexit

            GLC_SERVER__AUTH__ENROLLMENT_TOKEN="$(<"$CREDENTIALS_DIRECTORY/enrollmentToken")" \
            ${cfg.package}/bin/graylog-collector supervisor
          '';
        };
      }
    ]
  );
}
