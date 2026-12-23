{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-legacy.url = "github:NixOS/nixpkgs/bc947f541ae55e999ffdb4013441347d83b00feb";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-legacy,
      home-manager,
      catppuccin,
      ...
    }:
    let
      system = "x86_64-linux";
      mkHome =
        username: machine:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          extraSpecialArgs.legacyPkgs = nixpkgs-legacy.legacyPackages.${system};
          modules = [
            catppuccin.homeModules.catppuccin
            ./home
            machine
            {
              home = {
                inherit username;
                homeDirectory = "/home/${username}";
              };
            }
          ];
        };
    in
    {
      homeConfigurations = {
        desktop = mkHome "aprilia" ./machines/desktop;
        lenovo = mkHome "april" ./machines/lenovo;
      };
      nixosModules.lenovo = {
        imports = [
          catppuccin.nixosModules.catppuccin
          ./nixos/lenovo
        ];
      };
    };
}
