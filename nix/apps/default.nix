{ self
, nixpkgs
, system
,
}:
let
  inherit (nixpkgs) lib;
  pkgs = nixpkgs.legacyPackages.${system};
  packages = self.packages.${system};

  updater = pkgs.writeShellApplication {
    name = "graylog-update";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      gnused
      gnutar
      jq
      nix
    ];
    text = builtins.readFile ./update.sh;
  };

  app = pkg: bin: description: {
    type = "app";
    program = "${pkg}/bin/${bin}";
    meta.description = description;
  };
in
rec {
  graylog = app packages.server "graylogctl" "Graylog Open server";
  graylog-enterprise = app packages.enterprise "graylogctl" "Graylog Enterprise server";
  graylog-forwarder = app packages.forwarder "graylog-forwarder" "Graylog Forwarder";
  graylog-sidecar = app packages.sidecar "graylog-sidecar" "Graylog Sidecar";
  graylog-collector = app packages.collector "graylog-collector" "Graylog Collector";
  filebeat = app packages.filebeat "filebeat" "Elastic Filebeat 9.x";
  metricbeat = app packages.metricbeat "metricbeat" "Elastic Metricbeat 9.x";
  auditbeat = app packages.auditbeat "auditbeat" "Elastic Auditbeat 9.x";
  heartbeat = app packages.heartbeat "heartbeat" "Elastic Heartbeat 9.x";
  packetbeat = app packages.packetbeat "packetbeat" "Elastic Packetbeat 9.x";
  update = app updater "graylog-update" "Bump pinned Graylog versions and hashes to latest upstream";
  default = graylog;
}
  // lib.optionalAttrs (lib.hasSuffix "-linux" system) {
  graylog-datanode = app packages.datanode "graylog-datanode" "Graylog DataNode";
}
