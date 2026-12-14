{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (nixpkgs) lib;
  inherit (import ../helpers.nix { inherit nixpkgs system; }) evalSystem serverCredentials;

  # the shim's stock-services.graylog handling: the nixpkgs module no longer
  # evaluates at all (its default package is one of the deprecated ones —
  # forcing `warnings` walks the unit config and hits the throw), while the
  # flake's own service evals clean
  legacy = evalSystem [
    self.nixosModules.graylog-deprecation
    { services.graylog.enable = true; }
  ];
  migrated = evalSystem [
    self.nixosModules.graylog-deprecation
    self.nixosModules.graylog
    {
      services.graylog = {
        enable = true;
        credentials = serverCredentials;
      };
    }
  ];
  legacyThrew = !(builtins.tryEval legacy.config.warnings).success;
  migratedWarnings = builtins.tryEval migrated.config.warnings;
  migratedClean =
    migratedWarnings.success
    && !lib.any (lib.hasInfix "deprecated in nixpkgs-unstable") migratedWarnings.value;
in
pkgs.runCommand "graylog-deprecation-services-module-eval" { } ''
  ${lib.optionalString (!legacyThrew) "echo 'graylog-deprecation: stock services.graylog still evaluates' >&2; exit 1"}
  ${lib.optionalString (!migratedClean) "echo 'graylog-deprecation: the flake's own services.graylog is not clean' >&2; exit 1"}
  touch $out
''
