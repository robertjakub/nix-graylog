# Helpers shared by the NixOS modules in this directory.
{
  # Render a settings attrset as a Graylog-style INI file with a single
  # global section; list values become repeated keys.
  mkConfFile =
    { pkgs
    , name
    , settings
    ,
    }:
    pkgs.writeText name (
      pkgs.lib.generators.toINIWithGlobalSection { listsAsDuplicateKeys = true; } {
        globalSection = settings;
      }
    );

  # Shared user/group setup for services running under the default "graylog"
  # user; a no-op when a custom user is configured.
  mkUserConfig =
    { lib
    , cfg
    , extraGroups ? [ ]
    ,
    }:
    {
      users.users = lib.mkIf (cfg.user == "graylog") {
        graylog = {
          isSystemUser = true;
          group = "graylog";
          description = "Graylog server daemon user";
          inherit extraGroups;
        };
      };
      users.groups = lib.mkIf (cfg.user == "graylog") { graylog = { }; };
    };

  # Store path holding the default local MongoDB connection string, used as
  # the internal mongodbUriSecret when enableLocalMongoDB is set.
  defaultMongodbUri = pkgs: pkgs.writeText "graylog-mongodburi" "mongodb://127.0.0.1:27017/graylog";

  # Common systemd sandbox for the service units. Deliberately omitted:
  # MemoryDenyWriteExecute and SystemCallFilter (break the JVMs' JIT) and
  # ProcSubset/ProtectProc (break /proc/meminfo probing by JVMs and Go).
  hardening =
    { lib
    , privateDevices ? true
    , caps ? [ ]
    ,
    }:
    {
      NoNewPrivileges = true;
      PrivateDevices = privateDevices;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_NETLINK"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      LockPersonality = true;
      RemoveIPC = true;
      SystemCallArchitectures = "native";
      UMask = "0077";
      CapabilityBoundingSet = caps;
    };

  # Credential options shared by the server and DataNode services; secrets
  # stay out of the world-readable config and reach the unit as systemd
  # credentials instead.
  credentialOptions =
    { lib
    , cfg
    , mongodbUriDefault
    ,
    }:
    {
      credentials = lib.mkOption {
        description = ''
          Secret material for the service, passed to the unit as systemd
          credentials instead of being written to the world-readable config.
        '';
        type = lib.types.submodule {
          options = {
            passwordSecretFile = lib.mkOption {
              type = lib.types.path;
              description = ''
                Path of the file containing the secret to secure/pepper the stored user passwords here.

                You MUST set a secret here. Use at least 64 characters.
                Generate one by using for example: pwgen -N 1 -s 96
              '';
            };

            rootPasswordSha2File = lib.mkOption {
              type = lib.types.path;
              description = ''
                Path of the file containing a hash password for the root user.

                You MUST specify a hash password for the root user (which you only need
                to initially set up the system and in case you lose connectivity to your
                authentication backend). This password cannot be changed using the API
                or via the web interface. If you need to change it, modify it here.

                Create one by using for example: echo -n yourpassword | shasum -a 256
                and use the resulting hash value as string for the option.
              '';
            };

            mongodbUriFile = lib.mkOption {
              type = lib.types.path;
              description = ''
                Path to a file that contains the MongoDB connection string.
                See http://docs.mongodb.org/manual/reference/connection-string/ for details.
              '';
            };

            mongodbUri = lib.mkOption {
              type = lib.types.path;
              internal = true;
              default = if cfg.enableLocalMongoDB then mongodbUriDefault else cfg.credentials.mongodbUriFile;
              description = "Internal MongoDB connection string.";
            };
          };
        };
      };
    };
}
