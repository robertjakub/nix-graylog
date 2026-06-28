self: super: rec {

  graylog-collector = super.callPackage ./pkgs/graylog-collector/package.nix { };
  graylog-datanode_71 = super.callPackage ./pkgs/graylog-datanode_71/package.nix { };
  graylog-enterprise_70 = super.callPackage ./pkgs/graylog-enterprise_70/package.nix { };
  graylog-enterprise_71 = super.callPackage ./pkgs/graylog-enterprise_71/package.nix { };
  graylog_63 = super.callPackage ./pkgs/graylog_63/package.nix { };
  graylog_70 = super.callPackage ./pkgs/graylog_70/package.nix { };
  graylog_71 = super.callPackage ./pkgs/graylog_71/package.nix { };
  graylog-forwarder_7 = super.callPackage ./pkgs/graylog-forwarder_7/package.nix { };
  graylog-sidecar = super.callPackage ./pkgs/graylog-sidecar/package.nix { };

  graylog = graylog_71;
  graylog-datanode = graylog-datanode_71;
  graylog-enterprise = graylog-enterprise_71;
  graylog-forwarder = graylog-forwarder_7;
}
