{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (nixpkgs) lib;
  args = { inherit self nixpkgs system pkgs; };
  linux = lib.hasSuffix "-linux" system;
  packages = self.packages.${system};

  # every check that runs on all systems
  common =
    (import ./packages.nix args)
    // {
      fmt = import ./fmt.nix args;
      graylog-deprecation-module = import ./deprecation.nix args;
    };

  # eval-only module checks plus the linux-only DataNode builds
  linuxOnly = {
    datanode_63 = packages.datanode_63;
    datanode_70 = packages.datanode_70;
    datanode_71 = packages.datanode_71;
    datanode_72 = packages.datanode_72;

    graylog-module = import ./modules/graylog.nix args;
    graylog-datanode-module = import ./modules/datanode.nix args;
    graylog-forwarder-module = import ./modules/forwarder.nix args;
    graylog-sidecar-module = import ./modules/sidecar.nix args;
    graylog-collector-module = import ./modules/collector.nix args;
    graylog-deprecation-services-module = import ./modules/deprecation.nix args;
  };
in
common // lib.optionalAttrs linux linuxOnly
