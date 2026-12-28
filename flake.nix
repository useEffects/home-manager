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
    azure-lab-settings = {
      url = "path:./nixos/homelab-topology/lab-defaults";
      flake = false;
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
      azure-lab-settings,
      ...
    }:
    let
      system = "x86_64-linux";
      inherit (nixpkgs) lib;
      hosts = {
        desktop = ./hosts/desktop;
        lenovo = ./hosts/lenovo;
      };
      localAccount = host: import (host + "/account.nix");
      serverModules = {
        homelab = [ ./hosts/homelab/system.nix ];
        homelab-identity = [ ./hosts/homelab-identity/system.nix ];
        homelab-recovery = serverModules.homelab ++ [ ./hosts/homelab/recovery.nix ];
      };
      mkHome =
        host: user:
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          extraSpecialArgs = {
            legacyPkgs = nixpkgs-legacy.legacyPackages.${system};
            plasmaPkgs = nixpkgs-system.legacyPackages.${system};
          };
          modules = [
            catppuccin.homeModules.catppuccin
            ./home
            (host + "/home.nix")
            { home = user; }
          ];
        };
      homeConfigurations = lib.mapAttrs (_: host: mkHome host (localAccount host)) hosts;
      mkSystemModule =
        user:
        { pkgs, ... }:
        {
          imports = [
            catppuccin.nixosModules.catppuccin
            ./nixos/common
          ];
          users.users.${user.username} = {
            isNormalUser = true;
            home = user.homeDirectory;
            createHome = true;
            shell = pkgs.zsh;
            extraGroups = [
              "networkmanager"
              "wheel"
            ];
          };
        };
      machineModule = name: host: {
        imports = [
          (mkSystemModule (localAccount host))
        ]
        ++ lib.optional (name == "desktop") ./hosts/desktop/aprilia.nix;
      };
      provisionedHosts = lib.filterAttrs (
        _: host:
        builtins.pathExists (host + "/hardware-configuration.nix")
        && builtins.pathExists (host + "/system.nix")
      ) hosts;
      azureArm = import ./nixos/homelab-topology/azure-arm.nix;
      topologyAccounts = {
        juniper = import ./hosts/juniper/account.nix;
        mayzee = import ./hosts/mayzee/account.nix;
        aprilia = localAccount hosts.desktop;
      };
      topologyHost =
        role:
        import ./nixos/homelab-topology/host.nix {
          inherit role;
          inherit (topologyAccounts.${role}) username;
        };
      topologyModules = role: [
        (topologyHost role)
        (import ./nixos/homelab-topology/azure-host.nix { inherit role; })
      ];
      topologyRoles = [
        "juniper"
        "mayzee"
        "aprilia"
      ];
      topologyApps = {
        juniper = [ ./hosts/juniper ];
        mayzee = [
          ./hosts/mayzee/apps.nix
          ./hosts/mayzee/backup.nix
        ];
        aprilia = [ ./hosts/desktop/aprilia.nix ];
      };
      topologyProfile = role: {
        imports = [
          catppuccin.nixosModules.catppuccin
          (topologyHost role)
        ]
        ++ topologyApps.${role};
      };
      topologyLayout = import ./nixos/homelab-topology/layout.nix;
      seedLayout = {
        layout = topologyLayout;
        accounts = lib.mapAttrs (_: account: account.username) topologyAccounts;
        tunnels = lib.genAttrs topologyRoles (
          role:
          import ./nixos/homelab-topology/tunnels.nix {
            inherit role;
            azureLab = true;
            edgeEndpoint = topologyLayout.azure.linkEndpoint;
            mayzeeLanAddress = topologyLayout.azure.mayzee;
            publicKeys = lib.genAttrs [
              "juniperApp"
              "mayzeeApp"
              "mayzeeAdmin"
              "apriliaApp"
              "apriliaAdmin"
              "operator"
            ] (name: name);
          }
        );
      };
      azureSeed =
        role:
        nixpkgs-system.lib.nixosSystem {
          modules = topologyModules role ++ [
            {
              documentation.enable = false;
              image.baseName = "${role}-azure-seed";
              virtualisation.diskSize = 4096;
            }
          ];
        };
      systemPkgs = nixpkgs-system.legacyPackages.${system};
      azureLabSettings = lib.importJSON "${azure-lab-settings}/settings.json";
    in
    {
      inherit homeConfigurations;
      packages.${system} = {
        lenovo-april-migration = homeConfigurations.lenovo.activationPackage;
        azure-homelab-arm = systemPkgs.writeText "azure-homelab.json" (builtins.toJSON azureArm);
        azure-seed-credentials = systemPkgs.writeShellApplication {
          name = "azure-seed-credentials";
          runtimeInputs = with systemPkgs; [
            python3
            wireguard-tools
            openssh
          ];
          text = ''
            exec python3 ${./nixos/homelab-topology/prepare-seed.py} \
              ${systemPkgs.writeText "homelab-seed-layout.json" (builtins.toJSON seedLayout)} "$@"
          '';
        };
        azure-seeds = systemPkgs.linkFarm "azure-homelab-seeds" (
          map (role: {
            name = role;
            path = (azureSeed role).config.system.build.azureImage;
          }) topologyRoles
        );
      };
      devShells.${system}.azure-homelab = systemPkgs.mkShellNoCC {
        packages = with systemPkgs; [
          azure-cli
          azure-storage-azcopy
          libguestfs-with-appliance
          wireproxy
          sops
          ssh-to-age
        ];
      };
      lib.azureHomelabArm = azureArm;
      nixosModules = lib.mapAttrs machineModule hosts // lib.genAttrs topologyRoles topologyProfile;
      nixosConfigurations =
        lib.mapAttrs (
          name: host:
          nixpkgs-system.lib.nixosSystem {
            modules = [
              (machineModule name host)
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
        ) serverModules
        // lib.genAttrs topologyRoles (
          role:
          nixpkgs-system.lib.nixosSystem {
            modules = [
              (topologyProfile role)
              sops-nix.nixosModules.sops
              (import ./nixos/homelab-topology/azure-host.nix { inherit role; })
              (import ./nixos/homelab-topology/azure-services.nix {
                inherit role;
                settingsPath = azure-lab-settings.outPath;
              })
              { homelab.azureRehearsal = azureLabSettings; }
            ];
          }
        );
    };
}
