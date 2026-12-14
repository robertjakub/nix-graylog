{ self
, nixpkgs
, system
, ...
}:
let
  packages = self.packages.${system};
  inherit (nixpkgs) lib;
in
# every package the flake exposes on all systems
lib.genAttrs [
  "server_63"
  "server_70"
  "server_71"
  "server_72"
  "enterprise_63"
  "enterprise_70"
  "enterprise_71"
  "enterprise_72"
  "forwarder_7"
  "collector"
  "sidecar"
  "filebeat_9"
  "metricbeat_9"
  "auditbeat_9"
  "heartbeat_9"
  "packetbeat_9"
  # the combined env builds every plugin from the scope
  "plugins-env"
]
  (name: packages.${name})
