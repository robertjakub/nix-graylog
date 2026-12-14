{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem;
  eval = evalSystem [
    self.nixosModules.graylog-sidecar
    {
      services.graylog-sidecar = {
        enable = true;
        settings.server_url = "http://graylog.example.com:9000/api/";
        credentials.apiTokenFile = "/run/keys/api_token";
      };
    }
  ];
in
pkgs.runCommand "graylog-sidecar-module-eval" { } ''
  test -n "${toString eval.config.systemd.units."graylog-sidecar.service".text}"
  touch $out
''
