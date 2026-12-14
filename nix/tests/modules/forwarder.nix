{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem;
  eval = evalSystem [
    self.nixosModules.graylog-forwarder
    {
      services.graylog-forwarder = {
        enable = true;
        settings.forwarder_server_hostname = "graylog.example.com";
        credentials.grpcApiTokenFile = "/run/keys/api_token";
      };
    }
  ];
in
pkgs.runCommand "graylog-forwarder-module-eval" { } ''
  test -n "${toString eval.config.systemd.units."graylog-forwarder.service".text}"
  touch $out
''
