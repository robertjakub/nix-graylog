# Deprecation shim for nixpkgs-unstable: every Graylog package still
# shipped there throws on evaluation and points at this flake instead.
# Import standalone, or through nixosModules.default.
{ config
, lib
, options
, ...
}:
let
  flakeRef = "github:robertjakub/nix-graylog";

  # nixpkgs-style deprecation: a plain throw, surfacing wherever the
  # stale package is referenced.
  deprecate =
    name: replacement:
    throw "${name} has been deprecated in nixpkgs-unstable — use the nix-graylog flake (${flakeRef}) instead: ${replacement}";

  deprecationOverlay = final: prev: {
    # Graylog Open 6.0/6.1 — the only server packages left in nixpkgs; the
    # flake packages the 6.3 line and the current 7.x line
    "graylog-6_0" =
      deprecate "graylog-6_0" "packages.<system>.server_63, or the current server_70/71/72 line";
    "graylog-6_1" =
      deprecate "graylog-6_1" "packages.<system>.server_63, or the current server_70/71/72 line";

    # plain `graylog` is gone from nixpkgs: hand migrations the pointer
    # instead of an attribute-missing error (a nix-graylog overlay applied
    # earlier wins through the `or` fallback)
    graylog = prev.graylog or (deprecate "graylog" "packages.<system>.server");

    # stale plugin scope (upstreams targeting Graylog 2.4-3.3); the flake
    # ships current plugins as plugins/plugins-env and its own plugins scope
    graylogPlugins = deprecate "graylogPlugins" "packages.<system>.plugins, or the nix-graylog overlay's plugins scope";
  };
in
{
  nixpkgs.overlays = [ deprecationOverlay ];

  # nixpkgs' stock services.graylog module is superseded by
  # nixosModules.graylog, which also disables it — declaring the same
  # options here would clash, so the stock module stays declarable. Hosts
  # still enabling it with the default package fail during eval (the stock
  # default is pkgs.graylog, caught by the overlay's `or` fallback above);
  # with a custom package they get the warning below instead.
  warnings =
    let
      stockServiceUsed = config.services.graylog.enable or false;
      flakeModuleActive = options.services.graylog or { } ? enableLocalMongoDB;
    in
    lib.mkIf (stockServiceUsed && !flakeModuleActive) [
      "services.graylog (the nixpkgs module) is deprecated in nixpkgs-unstable — import nix-graylog's nixosModules.graylog instead (${flakeRef})"
    ];
}
