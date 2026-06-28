{ system, self, ... }:
let
  pkgs = self.legacyPackages.${system};
in
{
  graylog = pkgs.graylog;
  graylog_63 = pkgs.graylog_63;
  graylog_70 = pkgs.graylog_70;
  graylog_71 = pkgs.graylog_71;
  graylog-datanode = pkgs.graylog-datanode;
  graylog-datanode_71 = pkgs.graylog-datanode_71;
  graylog-enterprise = pkgs.graylog-enterprise;
  graylog-enterprise_70 = pkgs.graylog-enterprise_70;
  graylog-enterprise_71 = pkgs.graylog-enterprise_71;
  graylog-forwarder = pkgs.graylog-forwarder;
  graylog-forwarder_7 = pkgs.graylog-forwarder_7;
  graylog-collector = pkgs.graylog-collector;
  graylog-sidecar = pkgs.graylog-sidecar;
}
