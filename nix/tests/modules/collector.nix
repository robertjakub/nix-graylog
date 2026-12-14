{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem;
  eval = evalSystem [
    self.nixosModules.graylog-collector
    {
      services.graylog-collector = {
        enable = true;
        enrollmentEndpoint = "https://graylog.example.com";
        credentials.enrollmentTokenFile = "/run/keys/enrollment_token";
      };
    }
  ];
in
pkgs.runCommand "graylog-collector-module-eval" { } ''
  test -n "${toString eval.config.systemd.units."graylog-collector.service".text}"
  touch $out
''
