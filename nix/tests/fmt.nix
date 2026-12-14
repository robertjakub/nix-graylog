{ self
, pkgs
, ...
}:
# formatter enforced: the check fails when any .nix file drifts
# (same nixpkgs-fmt as `nix fmt`, same nixpkgs pin)
pkgs.runCommand "graylog-fmt-check" { } ''
  cd ${self}
  ${pkgs.nixpkgs-fmt}/bin/nixpkgs-fmt --check .
  touch $out
''
