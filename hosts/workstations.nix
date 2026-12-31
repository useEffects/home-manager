{ inputs, system }:
let
  inherit (inputs)
    nixpkgs
    nixpkgs-system
    nixpkgs-legacy
    home-manager
    catppuccin
    ;
  inherit (nixpkgs) lib;

  hosts = {
    desktop = {
      account = import ./desktop/account.nix;
      homeModule = ./desktop/home.nix;
      hardwareConfiguration = ./desktop/hardware-configuration.nix;
      systemModule = ./desktop/system.nix;
      extraSystemModules = [ ./desktop/aprilia.nix ];
    };
    lenovo = {
      account = import ./lenovo/account.nix;
      homeModule = ./lenovo/home.nix;
      hardwareConfiguration = ./lenovo/hardware-configuration.nix;
      systemModule = ./lenovo/system.nix;
      extraSystemModules = [ ];
    };
  };
  provisionedHosts = lib.filterAttrs (
    _: host: builtins.pathExists host.hardwareConfiguration && builtins.pathExists host.systemModule
  ) hosts;

  workstationModule =
    account:
    { pkgs, ... }:
    {
      imports = [
        catppuccin.nixosModules.catppuccin
        ../nixos/common
      ];
      users.users.${account.username} = {
        isNormalUser = true;
        home = account.homeDirectory;
        createHome = true;
        shell = pkgs.zsh;
        extraGroups = [
          "networkmanager"
          "wheel"
        ];
      };
    };
  nixosModules = lib.mapAttrs (_: host: {
    imports = [ (workstationModule host.account) ] ++ host.extraSystemModules;
  }) hosts;
  nixosConfigurations = lib.mapAttrs (
    name: host:
    nixpkgs-system.lib.nixosSystem {
      modules = [
        nixosModules.${name}
        host.systemModule
      ];
    }
  ) provisionedHosts;
in
{
  inherit nixosModules nixosConfigurations;
  homeConfigurations = lib.mapAttrs (
    name: host:
    home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.${system};
      extraSpecialArgs = {
        legacyPkgs = nixpkgs-legacy.legacyPackages.${system};
        # Office Shell loads QML and helpers into the system's patched KDE session.
        plasmaPkgs =
          if name == "lenovo" then
            nixosConfigurations.${name}.pkgs
          else
            nixpkgs-system.legacyPackages.${system};
      };
      modules = [
        catppuccin.homeModules.catppuccin
        ../home
        host.homeModule
        { home = host.account; }
      ];
    }
  ) hosts;
}
