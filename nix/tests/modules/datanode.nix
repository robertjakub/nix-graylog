{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem serverCredentials;
  eval = evalSystem [
    self.nixosModules.graylog-datanode
    {
      services.graylog-datanode = {
        enable = true;
        credentials = serverCredentials;
      };
    }
  ];
in
pkgs.runCommand "graylog-datanode-module-eval" { } ''
  test -n "${toString eval.config.systemd.units."graylog-datanode.service".text}"
  test -n "${toString eval.config.environment.etc."graylog/datanode/datanode.conf".source}"
  touch $out
''
