{
  description = "Graylog Flake";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      systems = [
        "x86_64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
        "aarch64-linux"
      ];
      allSystems = inputs.nixpkgs.lib.systems.flakeExposed;
      forSystems = systems: f: nixpkgs.lib.genAttrs systems (system: f system);
      mkPkgs =
        nixpkgs: system:
        import nixpkgs {
          inherit system;
          overlays = [ self.overlays.pkgs ];
        };
      mkLegacyPackagesFor = nixpkgs: forSystems systems (mkPkgs nixpkgs);
    in
    {
      devShells = forSystems allSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            buildInputs = with pkgs; [
              nixfmt
              nixpkgs-fmt
            ];
          };
        }
      );

      nixosModules = {
        overlays =
          { config, pkgs, ... }:
          {
            nixpkgs.overlays = [
              (final: prev: {
                graylog = import self.inputs.nixpkgs {
                  system = prev.stdenv.hostPlatform.system;
                  config = { inherit (prev.config) allowUnfree allowUnfreePredicate; };
                  overlays = [ self.overlays.pkgs ];
                };
              })
            ];
          };
        baseModules = import ./modules.nix;
      };

      overlays.pkgs = import ./overlays.nix;
      legacyPackages = mkLegacyPackagesFor nixpkgs;
      packages = forSystems systems (system: import ./packages.nix { inherit system self; });
    };
}
