{
  description = "Stremio's fastest torrent/debrid search add-on";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: nixpkgs.legacyPackages.${system};
    in
    {
      packages = forAllSystems (system: rec {
        comet = (pkgsFor system).callPackage ./nix/package.nix { };
        default = comet;
      });

      overlays.default = final: _prev: {
        comet = final.callPackage ./nix/package.nix { };
      };

      nixosModules.comet = ./nix/module.nix;
      nixosModules.default = self.nixosModules.comet;

      devShells = forAllSystems (system: {
        default = (pkgsFor system).mkShell {
          packages = [ self.packages.${system}.comet.pythonEnv ];
        };
      });

      formatter = forAllSystems (system: (pkgsFor system).nixfmt-tree);
    };
}
