{self}: {
  config,
  lib,
  pkgs,
  ...
}: let
  libFile = import ./lib.nix;
  cfg = config.services.graylog-datanode;

  mongodb-uri = libFile.defaultMongodbUri pkgs;

  settings-ini = libFile.mkConfFile {
    inherit pkgs;
    name = "graylog-datanode.conf";
    settings = cfg.settings;
  };

  override-ini = libFile.mkConfFile {
    inherit pkgs;
    name = "graylog-datanode-overrides.conf";
    settings = cfg.overrides;
  };
in {
  options.services.graylog-datanode =
    {
      enable = lib.mkEnableOption "Graylog DataNode, a bundled OpenSearch data node for Graylog";
      package = lib.mkOption {
        type = lib.types.package;
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.graylog-datanode;
        defaultText = lib.literalExpression "graylog-datanode";
        description = "The graylog-datanode package to run.";
      };

      enableLocalMongoDB = lib.mkEnableOption "a local MongoDB instance";

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Open the DataNode and OpenSearch TCP ports in the firewall (useful for multi-node clusters).";
      };

      settings = lib.mkOption {
        default = {};
        type = lib.types.submodule {
          freeformType = lib.types.anything;
          options = {
            node_id_file = lib.mkOption {
              type = lib.types.str;
              default = "/var/lib/graylog-datanode/node-id";
              description = "Path of the file containing the graylog-datanode node-id.";
            };

            root_username = lib.mkOption {
              type = lib.types.str;
              default = "admin";
              description = "Name of the default administrator user.";
            };

            config_location = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "/etc/graylog/datanode";
            };

            datanode_http_port = lib.mkOption {
              type = lib.types.port;
              default = 8999;
              description = "TCP port the DataNode REST API listens on.";
            };

            opensearch_http_port = lib.mkOption {
              type = lib.types.port;
              default = 9200;
              description = "TCP port the bundled OpenSearch HTTP interface listens on.";
            };

            opensearch_transport_port = lib.mkOption {
              type = lib.types.port;
              default = 9300;
              description = "TCP port for OpenSearch internal node-to-node communication.";
            };

            opensearch_config_location = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "${cfg.opensearch_datadir}/config";
            };

            opensearch_data_location = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "${cfg.opensearch_datadir}/data";
            };

            opensearch_logs_location = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "${cfg.opensearch_datadir}/logs";
            };

            opensearch_heap = lib.mkOption {
              type = lib.types.str;
              default = "2g";
              example = "4g";
              description = ''
                Heap size for the bundled OpenSearch JVM. The DataNode warns if
                this exceeds the memory available to its own JVM.
              '';
            };

            opensearch_location = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "${cfg.package}/dist";
            };

            opensearch_configuration_overrides_file = lib.mkOption {
              type = lib.types.str;
              internal = true;
              default = "${cfg.settings.config_location}/override.conf";
            };
          };
        };
        description = ''
          Configuration for Graylog DataNode, as a structured Nix attribute set.

          If you specify settings here, they will be used as persistent
          configuration and the DataNode will retain the same configuration
          across restarts.

          For a complete list of available options, see:
          https://go2docs.graylog.org/current/setting_up_graylog/server_configuration_settings_reference.htm
        '';
      };

      overrides = lib.mkOption {
        default = {};
        type = lib.types.submodule {freeformType = lib.types.anything;};
        description = ''
          OpenSearch configuration overrides, written to override.conf and
          applied on top of the DataNode's generated OpenSearch config.
        '';
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = "graylog";
        description = "User account under which graylog-datanode runs.";
      };

      opensearch_datadir = lib.mkOption {
        type = lib.types.str;
        internal = true;
        default = "/var/lib/graylog-datanode/opensearch";
      };
    }
    // (libFile.credentialOptions {
      inherit lib cfg;
      mongodbUriDefault = mongodb-uri;
    });

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (libFile.mkUserConfig {inherit lib cfg;})

    {
      services.mongodb = lib.mkIf cfg.enableLocalMongoDB {enable = true;};

      networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [
        cfg.settings.datanode_http_port
        cfg.settings.opensearch_http_port
        cfg.settings.opensearch_transport_port
      ];

      systemd.tmpfiles.rules = [
        "d /etc/graylog/datanode - ${cfg.user} - - -"
        "d '${dirOf cfg.settings.node_id_file}' 0700 ${cfg.user} - - -"
        "d '${cfg.opensearch_datadir}' 0700 ${cfg.user} - - -"
        "d '${cfg.settings.opensearch_config_location}' 0700 ${cfg.user} - - -"
        "d '${cfg.settings.opensearch_data_location}' 0700 ${cfg.user} - - -"
        "d '${cfg.settings.opensearch_logs_location}' 0700 ${cfg.user} - - -"
      ];

      environment.etc."graylog/datanode/datanode.conf".source = "${settings-ini}";
      environment.etc."graylog/datanode/override.conf".source = "${override-ini}";
      environment.etc."graylog/datanode/jvm.options".source = "${cfg.package}/config/jvm.options";
      environment.etc."graylog/datanode/log4j2.xml".source = "${cfg.package}/config/log4j2.xml";

      systemd.services.graylog-datanode = {
        description = "Graylog DataNode Server";
        wantedBy = ["multi-user.target"];
        after = ["network.target"] ++ lib.optionals cfg.enableLocalMongoDB ["mongodb.service"];
        serviceConfig =
          {
            LoadCredential = [
              "passwordSecret:${cfg.credentials.passwordSecretFile}"
              "rootSha2:${cfg.credentials.rootPasswordSha2File}"
              "mongodbUri:${cfg.credentials.mongodbUri}"
            ];
            User = cfg.user;
            StateDirectory = "graylog-datanode";
            Restart = "on-failure";
            RestartSec = "10s";
            ReadWritePaths = ["/etc/graylog/datanode"];
          }
          // (libFile.hardening {inherit lib;});
        script = ''
          set -eou pipefail
          shopt -s inherit_errexit

          GRAYLOG_DATANODE_MONGODB_URI="$(<"$CREDENTIALS_DIRECTORY/mongodbUri")" \
          GRAYLOG_DATANODE_PASSWORD_SECRET="$(<"$CREDENTIALS_DIRECTORY/passwordSecret")" \
          GRAYLOG_DATANODE_ROOT_PASSWORD_SHA2="$(<"$CREDENTIALS_DIRECTORY/rootSha2")" \
          ${cfg.package}/bin/graylog-datanode datanode -f /etc/graylog/datanode/datanode.conf
        '';
      };
    }
  ]);
}
