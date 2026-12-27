{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-system.url = "github:NixOS/nixpkgs/1fbe61b5b2777efca71359c92e61e1a638760997";
    nixpkgs-legacy.url = "github:NixOS/nixpkgs/bc947f541ae55e999ffdb4013441347d83b00feb";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-system,
      nixpkgs-legacy,
      home-manager,
      catppuccin,
      disko,
      sops-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      inherit (nixpkgs) lib;
      primaryUser = import ./users/aprilia;
      hosts = {
        desktop = ./hosts/desktop;
        lenovo = ./hosts/lenovo;
      };
      serverModules = {
        homelab = [ ./hosts/homelab/system.nix ];
        homelab-identity = [ ./hosts/homelab-identity/system.nix ];
        homelab-recovery = serverModules.homelab ++ [ ./hosts/homelab/recovery.nix ];
      };
      mkHome =
        host: user: extraModules:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          extraSpecialArgs.legacyPkgs = nixpkgs-legacy.legacyPackages.${system};
          modules = [
            catppuccin.homeModules.catppuccin
            ./home
            (host + "/home.nix")
            { home = user; }
          ]
          ++ extraModules;
        };
      mkSystemModule =
        { pkgs, ... }:
        {
          imports = [
            catppuccin.nixosModules.catppuccin
            ./nixos/common
          ];
          users.users.${primaryUser.username} = {
            isNormalUser = true;
            home = primaryUser.homeDirectory;
            createHome = true;
            shell = pkgs.zsh;
            extraGroups = [
              "networkmanager"
              "wheel"
            ];
          };
        };
      provisionedHosts = lib.filterAttrs (
        _: host:
        builtins.pathExists (host + "/hardware-configuration.nix")
        && builtins.pathExists (host + "/system.nix")
      ) hosts;
    in
    {
      homeConfigurations = lib.mapAttrs (_: host: mkHome host primaryUser [ ]) hosts;
      packages.${system}.lenovo-april-migration =
        (mkHome hosts.lenovo {
          username = "april";
          homeDirectory = "/home/april";
        } [ ./hosts/lenovo/legacy-home.nix ]).activationPackage;
      nixosModules = lib.mapAttrs (_: _: mkSystemModule) hosts;
      nixosConfigurations =
        lib.mapAttrs (
          _: host:
          nixpkgs-system.lib.nixosSystem {
            modules = [
              mkSystemModule
              (host + "/system.nix")
            ];
          }
        ) provisionedHosts
        // lib.mapAttrs (
          _: modules:
          nixpkgs-system.lib.nixosSystem {
            modules = [
              catppuccin.nixosModules.catppuccin
              disko.nixosModules.disko
              sops-nix.nixosModules.sops
            ]
            ++ modules;
          }
        ) serverModules;
    };
}
