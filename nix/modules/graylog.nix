{self}: {
  config,
  lib,
  modulesPath,
  pkgs,
  ...
}: let
  libFile = import ./lib.nix;
  cfg = config.services.graylog;

  mongodb-uri = libFile.defaultMongodbUri pkgs;

  settings-ini = libFile.mkConfFile {
    inherit pkgs;
    name = "graylog.conf";
    settings = lib.filterAttrs (_: v: v != null) cfg.settings;
  };
in {
  # nixpkgs ships a services/logging/graylog.nix module that conflicts with
  # this one — disable it whenever this module is imported.
  disabledModules = [(modulesPath + "/services/logging/graylog.nix")];

  options.services.graylog =
    {
      enable = lib.mkEnableOption "Graylog Open, a log management solution";
      package = lib.mkOption {
        type = lib.types.package;
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.graylog;
        defaultText = lib.literalExpression "graylog";
        description = "The graylog package to run.";
        apply = pkg:
          pkg.override (old: {
            plugins = (old.plugins or []) ++ cfg.plugins;
          });
      };

      enableLocalMongoDB = lib.mkEnableOption "a local MongoDB instance";

      settings = lib.mkOption {
        default = {};
        type = lib.types.submodule {
          freeformType = lib.types.anything;
          options = {
            is_master = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Whether this is the master instance of your Graylog cluster.";
            };

            node_id_file = lib.mkOption {
              type = lib.types.str;
              default = "/var/lib/graylog/server/node-id";
              description = "Path of the file containing the graylog node-id.";
            };

            root_username = lib.mkOption {
              type = lib.types.str;
              default = "admin";
              description = "Name of the default administrator user.";
            };

            http_bind_address = lib.mkOption {
              type = lib.types.str;
              default = "127.0.0.1:9000";
              description = ''
                The network interface and port the Graylog HTTP interface binds to.
                Use 0.0.0.0:9000 to listen on all interfaces.
              '';
            };

            http_external_uri = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "https://graylog.example.com/";
              description = ''
                The external URI the Graylog web interface and REST API are
                reachable at, must end with a slash. If null (default), Graylog
                derives it from the request or the HTTP publish URI.
              '';
            };

            root_email = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "admin@example.com";
              description = "Email address of the default administrator user.";
            };

            root_timezone = lib.mkOption {
              type = lib.types.str;
              default = "UTC";
              example = "Europe/Warsaw";
              description = "Timezone (IANA name) used for the default administrator user and time-based dashboards.";
            };

            message_journal_dir = lib.mkOption {
              type = lib.types.str;
              default = "/var/lib/graylog/data/journal";
              description = ''
                The directory which will be used to store the message journal.
                The directory must be exclusively used by Graylog and must not contain
                any other files than the ones created by Graylog itself.
              '';
            };

            plugin_dir = lib.mkOption {
              type = lib.types.str;
              default = "/var/lib/graylog/plugins";
              apply = value:
                if (!cfg.mutablePlugins)
                then "${cfg.package}/plugin"
                else value;
              description = "Directory used to store Graylog server plugins.";
            };

            data_dir = lib.mkOption {
              type = lib.types.str;
              default = "/var/lib/graylog/data";
              description = "Directory used to store Graylog server state.";
            };

            mongodb_uri = lib.mkOption {
              type = lib.types.str;
              default = "mongodb://127.0.0.1:27017/graylog";
              description = ''
                MongoDB connection string.
                See http://docs.mongodb.org/manual/reference/connection-string/ for details.
              '';
            };

            elasticsearch_hosts = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [];
              apply = lib.concatStringsSep ",";
              example = lib.literalExpression ''[ "http://node1:9200" "http://user:password@node2:19200" ]'';
              description = ''
                List of valid URIs of the http ports of your elastic nodes. If one or more
                of your elasticsearch hosts require authentication, include the credentials
                in each node URI that requires authentication.
              '';
            };
          };
        };
        example = {
          is_master = true;
          http_bind_address = "127.0.0.1:9000";
          http_external_uri = "http://127.0.0.1:9000/";
          mongodb_uri = "mongodb://127.0.0.1:27017/graylog";
        };
        description = ''
          Configuration for Graylog, as a structured Nix attribute set.

          If you specify settings here, they will be used as persistent
          configuration and Graylog will retain the same configuration
          across restarts.

          For a complete list of available options, see:
          https://go2docs.graylog.org/current/setting_up_graylog/server_configuration_settings_reference.htm
        '';
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = "graylog";
        description = "User account under which graylog runs.";
      };

      javaOptions = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["-Xms2g" "-Xmx2g"];
        description = ''
          JVM options for the Graylog server, exported as JAVA_OPTS.

          Note: the graylogctl launcher treats JAVA_OPTS as a full replacement
          for its built-in defaults, which are
          `-Xms1g -Xmx1g -XX:+UseG1GC -server -XX:-OmitStackTraceInFastThrow
          -Dlog4j2.formatMsgNoLookups=true -Djdk.tls.acknowledgeCloseNotify=true`.
          Include them explicitly if a non-empty list is set here.
        '';
      };

      mutablePlugins = lib.mkEnableOption "Whether custom plugins can be installed, updated or uninstalled manually";

      plugins = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
        example = lib.literalExpression "with graylogPlugins; [ output-syslog ]";
        description = "List of plugins to add to Graylog.";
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

      systemd.tmpfiles.rules =
        [
          "d '${cfg.settings.message_journal_dir}' - ${cfg.user} - - -"
          "d '${dirOf cfg.settings.node_id_file}' 0700 ${cfg.user} - - -"
        ]
        ++ lib.optionals cfg.mutablePlugins [
          "d '${cfg.settings.plugin_dir}' 0755 ${cfg.user} - - -"
        ];

      systemd.services.graylog = {
        description = "Graylog Server";
        wantedBy = ["multi-user.target"];
        after = ["network.target"] ++ lib.optionals cfg.enableLocalMongoDB ["mongodb.service"];
        environment.GRAYLOG_CONF = "${settings-ini}";
        path = [
          pkgs.which
          pkgs.procps
        ];
        preStart = lib.optionalString cfg.mutablePlugins ''
          for f in ${cfg.package}/plugin/*; do
            ln -sfn "$f" "${cfg.settings.plugin_dir}/$(basename "$f")" || true
          done
        '';
        preStop = lib.optionalString cfg.mutablePlugins ''
          for f in ${cfg.package}/plugin/*; do
            rm -f "${cfg.settings.plugin_dir}/$(basename "$f")" || true
          done
        '';
        serviceConfig =
          {
            LoadCredential = [
              "passwordSecret:${cfg.credentials.passwordSecretFile}"
              "rootSha2:${cfg.credentials.rootPasswordSha2File}"
              "mongodbUri:${cfg.credentials.mongodbUri}"
            ];
            User = cfg.user;
            StateDirectory = "graylog";
            Restart = "on-failure";
            RestartSec = "10s";
            ReadWritePaths = lib.optionals cfg.mutablePlugins [cfg.settings.plugin_dir];
          }
          // (libFile.hardening {inherit lib;});
        script = ''
          set -eou pipefail
          shopt -s inherit_errexit

          ${lib.optionalString (cfg.javaOptions != []) ''JAVA_OPTS="${lib.concatStringsSep " " cfg.javaOptions}" \''}
          GRAYLOG_MONGODB_URI="$(<"$CREDENTIALS_DIRECTORY/mongodbUri")" \
          GRAYLOG_PASSWORD_SECRET="$(<"$CREDENTIALS_DIRECTORY/passwordSecret")" \
          GRAYLOG_ROOT_PASSWORD_SHA2="$(<"$CREDENTIALS_DIRECTORY/rootSha2")" \
          ${cfg.package}/bin/graylogctl run
        '';
      };
    }
  ]);
}
