{ pkgs }:
let
  inherit (pkgs) callPackage lib;

  # Graylog Open
  server_63 = callPackage ./server-63/package.nix { };
  server_70 = callPackage ./server-70/package.nix { };
  server_71 = callPackage ./server-71/package.nix { };
  server_72 = callPackage ./server-72/package.nix { };

  # Graylog Enterprise (unix)
  enterprise_63 = callPackage ./enterprise-63/package.nix { };
  enterprise_70 = callPackage ./enterprise-70/package.nix { };
  enterprise_71 = callPackage ./enterprise-71/package.nix { };
  enterprise_72 = callPackage ./enterprise-72/package.nix { };

  # collectors
  forwarder_7 = callPackage ./forwarder-7/package.nix { };
  collector = callPackage ./collector/package.nix { };
  sidecar = callPackage ./sidecar/package.nix { };

  # Elastic Beats 9.x collectors (sidecar-manageable)
  beats = callPackage ./beats-9/package.nix { };

  # server plugins: the scope of individual plugins plus a combined env
  # for the module's `plugins` option; callPackage wraps the scope with
  # override* function attrs, so keep derivations only
  plugins = lib.filterAttrs (_: lib.isDerivation) (
    callPackage ./plugins/package.nix { graylogPackage = server_72; }
  );

  plugins-env = pkgs.buildEnv {
    name = "graylog-plugins";
    paths = lib.attrValues plugins;
    pathsToLink = [ "/plugin" ];
  };

  # linux-only distributions: defining them elsewhere would trip the
  # unsupported-system check (their meta.platforms is linux-only)
  linuxOnly = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux (
    let
      # Graylog DataNode (bundles OpenSearch)
      datanode_63 = callPackage ./datanode-63/package.nix { };
      datanode_70 = callPackage ./datanode-70/package.nix { };
      datanode_71 = callPackage ./datanode-71/package.nix { };
      datanode_72 = callPackage ./datanode-72/package.nix { };
    in
    {
      inherit
        datanode_63
        datanode_70
        datanode_71
        datanode_72
        ;
      datanode = datanode_72;
    }
  );
in
{
  inherit
    server_63
    server_70
    server_71
    server_72
    enterprise_63
    enterprise_70
    enterprise_71
    enterprise_72
    forwarder_7
    collector
    sidecar
    plugins
    plugins-env
    ;

  inherit (beats)
    filebeat_9
    metricbeat_9
    auditbeat_9
    heartbeat_9
    packetbeat_9
    ;

  # unversioned aliases: latest of each component
  server = server_72;
  enterprise = enterprise_72;
  forwarder = forwarder_7;
  filebeat = beats.filebeat_9;
  metricbeat = beats.metricbeat_9;
  auditbeat = beats.auditbeat_9;
  heartbeat = beats.heartbeat_9;
  packetbeat = beats.packetbeat_9;
  default = server_72;
}
  // linuxOnly
