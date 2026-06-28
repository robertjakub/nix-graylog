{ modulesPath, ... }:
{
  disabledModules = [ (modulesPath + "/services/logging/graylog.nix") ]; # FIXME

  imports = [
    ./modules/graylog.nix
    ./modules/graylog-datanode.nix
    ./modules/graylog-forwarder.nix
    ./modules/graylog-sidecar.nix
    ./modules/graylog-collector.nix
  ];
}
