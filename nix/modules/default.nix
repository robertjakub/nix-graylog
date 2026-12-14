{ self }:
let
  graylog = import ./graylog.nix { inherit self; };
  graylog-datanode = import ./graylog-datanode.nix { inherit self; };
  graylog-forwarder = import ./graylog-forwarder.nix { inherit self; };
  graylog-sidecar = import ./graylog-sidecar.nix { inherit self; };
  graylog-collector = import ./graylog-collector.nix { inherit self; };
  graylog-deprecation = import ./graylog-deprecation.nix;
in
{
  inherit
    graylog
    graylog-datanode
    graylog-forwarder
    graylog-sidecar
    graylog-collector
    graylog-deprecation
    ;

  default = {
    imports = [
      graylog
      graylog-datanode
      graylog-forwarder
      graylog-sidecar
      graylog-collector
      graylog-deprecation
    ];
  };
}
