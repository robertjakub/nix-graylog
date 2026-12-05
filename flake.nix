{
  description = "Graylog Open, Enterprise, DataNode and collectors";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {
    self,
    nixpkgs,
  }: let
    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
      # x86_64-darwin dropped by nixpkgs 26.11
    ];
    forAllSystems = nixpkgs.lib.genAttrs systems;
  in {
    packages = forAllSystems (system: let
      # Graylog is SSPL-licensed (nixpkgs-classified unfree): our own package
      # set instantiates nixpkgs with allowUnfree so the flake is self-contained
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      callPackage = pkgs.callPackage;
    in
      rec {
        # Graylog Open
        graylog_63 = callPackage ./nix/pkgs/graylog-63/package.nix {};
        graylog_70 = callPackage ./nix/pkgs/graylog-70/package.nix {};
        graylog_71 = callPackage ./nix/pkgs/graylog-71/package.nix {};
        graylog_72 = callPackage ./nix/pkgs/graylog-72/package.nix {};

        # Graylog Enterprise (unix)
        graylog-enterprise_63 = callPackage ./nix/pkgs/graylog-enterprise-63/package.nix {};
        graylog-enterprise_70 = callPackage ./nix/pkgs/graylog-enterprise-70/package.nix {};
        graylog-enterprise_71 = callPackage ./nix/pkgs/graylog-enterprise-71/package.nix {};
        graylog-enterprise_72 = callPackage ./nix/pkgs/graylog-enterprise-72/package.nix {};

        # collectors
        graylog-forwarder_7 = callPackage ./nix/pkgs/graylog-forwarder-7/package.nix {};
        graylog-collector = callPackage ./nix/pkgs/graylog-collector/package.nix {};
        graylog-sidecar = callPackage ./nix/pkgs/graylog-sidecar/package.nix {};

        # Elastic Beats 9.x collectors (sidecar-manageable)
        inherit
          (callPackage ./nix/pkgs/beats-9/package.nix {})
          filebeat_9
          metricbeat_9
          auditbeat_9
          heartbeat_9
          packetbeat_9
          ;

        # unversioned aliases: latest of each component
        graylog = graylog_72;
        graylog-enterprise = graylog-enterprise_72;
        graylog-forwarder = graylog-forwarder_7;
        filebeat = filebeat_9;
        metricbeat = metricbeat_9;
        auditbeat = auditbeat_9;
        heartbeat = heartbeat_9;
        packetbeat = packetbeat_9;
        default = graylog;
      }
      # server plugins: a combined env for the module's `plugins` option
      // (
        let
          # callPackage wraps the scope with override* function attrs — keep
          # derivations only
          plugins =
            pkgs.lib.filterAttrs (_: v: pkgs.lib.isDerivation v)
            (callPackage ./nix/pkgs/graylog-plugins/package.nix {
              graylogPackage = self.packages.${system}.graylog;
            });
        in {
          graylog-plugins = pkgs.buildEnv {
            name = "graylog-plugins";
            paths = pkgs.lib.attrValues plugins;
            pathsToLink = ["/plugin"];
          };
        }
      )
      # linux-only distributions: defining them elsewhere would trip the
      # unsupported-system check (their meta.platforms is linux-only)
      // nixpkgs.lib.optionalAttrs (nixpkgs.lib.hasSuffix "-linux" system)
      rec {
        # Graylog DataNode (bundles OpenSearch)
        graylog-datanode_63 = callPackage ./nix/pkgs/graylog-datanode-63/package.nix {};
        graylog-datanode_70 = callPackage ./nix/pkgs/graylog-datanode-70/package.nix {};
        graylog-datanode_71 = callPackage ./nix/pkgs/graylog-datanode-71/package.nix {};
        graylog-datanode_72 = callPackage ./nix/pkgs/graylog-datanode-72/package.nix {};

        graylog-datanode = graylog-datanode_72;
      });

    overlays.default = final: prev: let
      pkgs = self.packages.${final.stdenv.hostPlatform.system};
    in
      {
        inherit
          (pkgs)
          graylog
          graylog_63
          graylog_70
          graylog_71
          graylog_72
          graylog-enterprise
          graylog-enterprise_63
          graylog-enterprise_70
          graylog-enterprise_71
          graylog-enterprise_72
          graylog-forwarder
          graylog-forwarder_7
          graylog-collector
          graylog-sidecar
          filebeat
          metricbeat
          auditbeat
          heartbeat
          packetbeat
          filebeat_9
          metricbeat_9
          auditbeat_9
          heartbeat_9
          packetbeat_9
          ;

        # server plugins, nixpkgs-style scope: pkgs.graylogPlugins.<name>
        # (filter: callPackage wraps the scope with override* function attrs)
        graylogPlugins =
          final.recurseIntoAttrs
          (final.lib.filterAttrs (_: v: final.lib.isDerivation v) (
            final.callPackage ./nix/pkgs/graylog-plugins/package.nix {graylogPackage = final.graylog;}
          ));
      }
      # linux-only distributions: selecting them elsewhere would trip the
      # unsupported-system check (their meta.platforms is linux-only)
      // nixpkgs.lib.optionalAttrs final.stdenv.isLinux {
        inherit
          (pkgs)
          graylog-datanode
          graylog-datanode_63
          graylog-datanode_70
          graylog-datanode_71
          graylog-datanode_72
          ;
      };

    nixosModules.graylog = import ./nix/modules/graylog.nix {inherit self;};

    nixosModules.graylog-datanode = import ./nix/modules/graylog-datanode.nix {inherit self;};

    nixosModules.graylog-forwarder = import ./nix/modules/graylog-forwarder.nix {inherit self;};

    nixosModules.graylog-sidecar = import ./nix/modules/graylog-sidecar.nix {inherit self;};

    nixosModules.graylog-collector = import ./nix/modules/graylog-collector.nix {inherit self;};

    nixosModules.graylog-deprecation = import ./nix/modules/graylog-deprecation.nix;

    nixosModules.default = {
      imports = [
        self.nixosModules.graylog
        self.nixosModules.graylog-datanode
        self.nixosModules.graylog-forwarder
        self.nixosModules.graylog-sidecar
        self.nixosModules.graylog-collector
        self.nixosModules.graylog-deprecation
      ];
    };

    formatter = forAllSystems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in
      pkgs.writeShellApplication {
        name = "formatter";
        runtimeInputs = [pkgs.alejandra];
        text = ''
          if [ "$#" -eq 0 ]; then set -- .; fi
          exec alejandra "$@"
        '';
      });

    devShells = forAllSystems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      # maintainer tooling: format, lint the updater, poke versions
      default = pkgs.mkShell {
        packages = with pkgs; [
          alejandra
          shellcheck
          jq
          curl
          nix-update
        ];
      };
    });

    checks = forAllSystems (
      system: let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      in
        {
          # formatter enforced: the check fails when any .nix file drifts
          # (same alejandra as `nix fmt`, same nixpkgs pin)
          fmt = pkgs.runCommand "graylog-fmt-check" {} ''
            cd ${self}
            ${pkgs.alejandra}/bin/alejandra --check .
            touch $out
          '';

          graylog_63 = self.packages.${system}.graylog_63;
          graylog_70 = self.packages.${system}.graylog_70;
          graylog_71 = self.packages.${system}.graylog_71;
          graylog_72 = self.packages.${system}.graylog_72;
          graylog-enterprise_63 = self.packages.${system}.graylog-enterprise_63;
          graylog-enterprise_70 = self.packages.${system}.graylog-enterprise_70;
          graylog-enterprise_71 = self.packages.${system}.graylog-enterprise_71;
          graylog-enterprise_72 = self.packages.${system}.graylog-enterprise_72;
          graylog-forwarder_7 = self.packages.${system}.graylog-forwarder_7;
          graylog-collector = self.packages.${system}.graylog-collector;
          graylog-sidecar = self.packages.${system}.graylog-sidecar;
          filebeat_9 = self.packages.${system}.filebeat_9;
          metricbeat_9 = self.packages.${system}.metricbeat_9;
          auditbeat_9 = self.packages.${system}.auditbeat_9;
          heartbeat_9 = self.packages.${system}.heartbeat_9;
          packetbeat_9 = self.packages.${system}.packetbeat_9;
          # the combined env builds every plugin from the scope
          graylog-plugins = self.packages.${system}.graylog-plugins;

          # the deprecation shim: every nixpkgs graylog attr throws, plain
          # pkgs keeps evaluating (eval-only; runs on every platform)
          graylog-deprecation-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [self.nixosModules.graylog-deprecation];
            };
            threw = builtins.mapAttrs (_: v: !(builtins.tryEval v).success) {
              "graylog-6_0" = eval.pkgs."graylog-6_0";
              "graylog-6_1" = eval.pkgs."graylog-6_1";
              graylog = eval.pkgs.graylog;
              graylogPlugins = eval.pkgs.graylogPlugins;
            };
            kept = (builtins.tryEval eval.pkgs.lib.version).success;
          in
            pkgs.runCommand "graylog-deprecation-module-eval" {} ''
              ${nixpkgs.lib.concatStringsSep "\n" (nixpkgs.lib.mapAttrsToList (name: ok: nixpkgs.lib.optionalString (!ok) "echo 'graylog-deprecation: ${name} did not throw' >&2; exit 1") threw)}
              ${nixpkgs.lib.optionalString (!kept) "echo 'graylog-deprecation: shim broke pkgs evaluation' >&2; exit 1"}
              touch $out
            '';
        }
        // nixpkgs.lib.optionalAttrs (nixpkgs.lib.hasSuffix "-linux" system) {
          # linux-only distributions
          graylog-datanode_63 = self.packages.${system}.graylog-datanode_63;
          graylog-datanode_70 = self.packages.${system}.graylog-datanode_70;
          graylog-datanode_71 = self.packages.${system}.graylog-datanode_71;
          graylog-datanode_72 = self.packages.${system}.graylog-datanode_72;

          # Eval-only module checks: force the NixOS module configs without
          # touching a bootloader, so they stay cheap and pass on any host.
          graylog-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog
                {
                  services.graylog = {
                    enable = true;
                    credentials = {
                      passwordSecretFile = "/run/keys/password_secret";
                      rootPasswordSha2File = "/run/keys/root_sha2";
                      mongodbUriFile = "/run/keys/mongodb_uri";
                    };
                  };
                }
              ];
            };
          in
            pkgs.runCommand "graylog-module-eval" {} ''
              test -n "${toString eval.config.systemd.units."graylog.service".text}"
              test -n "${eval.config.systemd.services.graylog.environment.GRAYLOG_CONF}"
              touch $out
            '';

          graylog-datanode-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-datanode
                {
                  services.graylog-datanode = {
                    enable = true;
                    credentials = {
                      passwordSecretFile = "/run/keys/password_secret";
                      rootPasswordSha2File = "/run/keys/root_sha2";
                      mongodbUriFile = "/run/keys/mongodb_uri";
                    };
                  };
                }
              ];
            };
          in
            pkgs.runCommand "graylog-datanode-module-eval" {} ''
              test -n "${toString eval.config.systemd.units."graylog-datanode.service".text}"
              test -n "${toString eval.config.environment.etc."graylog/datanode/datanode.conf".source}"
              touch $out
            '';

          graylog-forwarder-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-forwarder
                {
                  services.graylog-forwarder = {
                    enable = true;
                    settings.forwarder_server_hostname = "graylog.example.com";
                    credentials.grpcApiTokenFile = "/run/keys/api_token";
                  };
                }
              ];
            };
          in
            pkgs.runCommand "graylog-forwarder-module-eval" {} ''
              test -n "${toString eval.config.systemd.units."graylog-forwarder.service".text}"
              touch $out
            '';

          graylog-sidecar-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-sidecar
                {
                  services.graylog-sidecar = {
                    enable = true;
                    settings.server_url = "http://graylog.example.com:9000/api/";
                    credentials.apiTokenFile = "/run/keys/api_token";
                  };
                }
              ];
            };
          in
            pkgs.runCommand "graylog-sidecar-module-eval" {} ''
              test -n "${toString eval.config.systemd.units."graylog-sidecar.service".text}"
              touch $out
            '';

          graylog-collector-module = let
            eval = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-collector
                {
                  services.graylog-collector = {
                    enable = true;
                    enrollmentEndpoint = "https://graylog.example.com";
                    credentials.enrollmentTokenFile = "/run/keys/enrollment_token";
                  };
                }
              ];
            };
          in
            pkgs.runCommand "graylog-collector-module-eval" {} ''
              test -n "${toString eval.config.systemd.units."graylog-collector.service".text}"
              touch $out
            '';

          # the shim's stock-services.graylog handling: the nixpkgs module
          # no longer evaluates at all (its default package is one of the
          # deprecated ones — forcing `warnings` walks the unit config and
          # hits the throw), while the flake's own service evals clean
          # (linux-gated like the other module checks)
          graylog-deprecation-services-module = let
            legacy = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-deprecation
                {services.graylog.enable = true;}
              ];
            };
            migrated = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.graylog-deprecation
                self.nixosModules.graylog
                {
                  services.graylog = {
                    enable = true;
                    credentials = {
                      passwordSecretFile = "/run/keys/password_secret";
                      rootPasswordSha2File = "/run/keys/root_sha2";
                      mongodbUriFile = "/run/keys/mongodb_uri";
                    };
                  };
                }
              ];
            };
            legacyThrew = !(builtins.tryEval legacy.config.warnings).success;
            migratedWarnings = builtins.tryEval migrated.config.warnings;
            migratedClean =
              migratedWarnings.success
              && !nixpkgs.lib.any (nixpkgs.lib.hasInfix "deprecated in nixpkgs-unstable") migratedWarnings.value;
          in
            pkgs.runCommand "graylog-deprecation-services-module-eval" {} ''
              ${nixpkgs.lib.optionalString (!legacyThrew) "echo 'graylog-deprecation: stock services.graylog still evaluates' >&2; exit 1"}
              ${nixpkgs.lib.optionalString (!migratedClean) "echo 'graylog-deprecation: the flake's own services.graylog is not clean' >&2; exit 1"}
              touch $out
            '';
        }
    );

    apps = forAllSystems (system: let
      updater = nixpkgs.legacyPackages.${system}.writeShellApplication {
        name = "graylog-update";
        runtimeInputs = with nixpkgs.legacyPackages.${system}; [
          coreutils
          curl
          gnused
          gnutar
          jq
          nix
        ];
        text = builtins.readFile ./nix/update.sh;
      };
    in
      rec {
        graylog = {
          type = "app";
          program = "${self.packages.${system}.graylog}/bin/graylogctl";
          meta.description = "Graylog Open server";
        };
        graylog-enterprise = {
          type = "app";
          program = "${self.packages.${system}.graylog-enterprise}/bin/graylogctl";
          meta.description = "Graylog Enterprise server";
        };
        graylog-forwarder = {
          type = "app";
          program = "${self.packages.${system}.graylog-forwarder}/bin/graylog-forwarder";
          meta.description = "Graylog Forwarder";
        };
        graylog-sidecar = {
          type = "app";
          program = "${self.packages.${system}.graylog-sidecar}/bin/graylog-sidecar";
          meta.description = "Graylog Sidecar";
        };
        graylog-collector = {
          type = "app";
          program = "${self.packages.${system}.graylog-collector}/bin/graylog-collector";
          meta.description = "Graylog Collector";
        };
        filebeat = {
          type = "app";
          program = "${self.packages.${system}.filebeat}/bin/filebeat";
          meta.description = "Elastic Filebeat 9.x";
        };
        metricbeat = {
          type = "app";
          program = "${self.packages.${system}.metricbeat}/bin/metricbeat";
          meta.description = "Elastic Metricbeat 9.x";
        };
        auditbeat = {
          type = "app";
          program = "${self.packages.${system}.auditbeat}/bin/auditbeat";
          meta.description = "Elastic Auditbeat 9.x";
        };
        heartbeat = {
          type = "app";
          program = "${self.packages.${system}.heartbeat}/bin/heartbeat";
          meta.description = "Elastic Heartbeat 9.x";
        };
        packetbeat = {
          type = "app";
          program = "${self.packages.${system}.packetbeat}/bin/packetbeat";
          meta.description = "Elastic Packetbeat 9.x";
        };
        update = {
          type = "app";
          program = "${updater}/bin/graylog-update";
          meta.description = "Bump pinned Graylog versions and hashes to latest upstream";
        };
        default = graylog;
      }
      // nixpkgs.lib.optionalAttrs (nixpkgs.lib.hasSuffix "-linux" system) {
        graylog-datanode = {
          type = "app";
          program = "${self.packages.${system}.graylog-datanode}/bin/graylog-datanode";
          meta.description = "Graylog DataNode";
        };
      });
  };
}
