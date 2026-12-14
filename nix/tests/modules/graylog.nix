{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem serverCredentials;
  eval = evalSystem [
    self.nixosModules.graylog
    {
      services.graylog = {
        enable = true;
        credentials = serverCredentials;
      };
    }
  ];
in
pkgs.runCommand "graylog-module-eval" { } ''
  test -n "${toString eval.config.systemd.units."graylog.service".text}"
  test -n "${eval.config.systemd.services.graylog.environment.GRAYLOG_CONF}"
  touch $out
''
