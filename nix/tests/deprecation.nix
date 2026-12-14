{ self
, nixpkgs
, system
, pkgs
,
}:
let
  inherit (nixpkgs) lib;
  inherit (import ./helpers.nix { inherit nixpkgs system; }) evalSystem;

  # the deprecation shim: every nixpkgs graylog attr throws, plain pkgs
  # keeps evaluating (eval-only; runs on every platform)
  eval = evalSystem [ self.nixosModules.graylog-deprecation ];
  threw = builtins.mapAttrs (_: v: !(builtins.tryEval v).success) {
    "graylog-6_0" = eval.pkgs."graylog-6_0";
    "graylog-6_1" = eval.pkgs."graylog-6_1";
    graylog = eval.pkgs.graylog;
    graylogPlugins = eval.pkgs.graylogPlugins;
  };
  kept = (builtins.tryEval eval.pkgs.lib.version).success;
in
pkgs.runCommand "graylog-deprecation-module-eval" { } ''
  ${lib.concatStringsSep "\n" (lib.mapAttrsToList (
      name: ok:
        lib.optionalString (!ok) "echo 'graylog-deprecation: ${name} did not throw' >&2; exit 1"
    )
    threw)}
  ${lib.optionalString (!kept) "echo 'graylog-deprecation: shim broke pkgs evaluation' >&2; exit 1"}
  touch $out
''
