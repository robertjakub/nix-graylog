{
  description = "Graylog Open, Enterprise, DataNode and collectors";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self
    , nixpkgs
    ,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      # Graylog is SSPL-licensed (nixpkgs-classified unfree): our own package
      # set instantiates nixpkgs with allowUnfree so the flake is self-contained
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
    in
    {
      packages = forAllSystems (system: import ./nix/pkgs { pkgs = pkgsFor system; });

      overlays.default = final: _prev: {
        graylog = import ./nix/pkgs { pkgs = final; };
      };

      nixosModules = import ./nix/modules { inherit self; };

      checks = forAllSystems (
        system:
        import ./nix/tests {
          inherit self nixpkgs system;
          pkgs = pkgsFor system;
        }
      );

      formatter = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        pkgs.writeShellScriptBin "formatter" ''exec ${pkgs.nixpkgs-fmt}/bin/nixpkgs-fmt "''${@:-.}"''
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          # maintainer tooling: format, lint the updater, poke versions
          default = pkgs.mkShell {
            packages = with pkgs; [
              nixpkgs-fmt
              shellcheck
              jq
              curl
              nix-update
            ];
          };
        }
      );

      apps = forAllSystems (system: import ./nix/apps { inherit self nixpkgs system; });
    };
}
