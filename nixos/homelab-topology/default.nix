{ inputs, system }:
let
  inherit (inputs)
    nixpkgs
    nixpkgs-system
    catppuccin
    sops-nix
    azure-lab-settings
    ;
  inherit (nixpkgs) lib;
  pkgs = nixpkgs-system.legacyPackages.${system};

  roles = [
    {
      name = "juniper";
      account = import ../../hosts/juniper/account.nix;
      appModules = [ ../../hosts/juniper ];
    }
    {
      name = "mayzee";
      account = import ../../hosts/mayzee/account.nix;
      appModules = [
        ../../hosts/mayzee/apps.nix
        ../../hosts/mayzee/backup.nix
      ];
    }
    {
      name = "aprilia";
      account = import ../../hosts/desktop/account.nix;
      appModules = [ ../../hosts/desktop/aprilia.nix ];
    }
  ];
  forRoles = f: builtins.listToAttrs (map (host: lib.nameValuePair host.name (f host)) roles);
  roleModule =
    host:
    import ./host.nix {
      role = host.name;
      inherit (host.account) username;
    };
  azurePlatform = host: import ./azure-host.nix { role = host.name; };

  nixosModules = forRoles (host: {
    imports = [
      catppuccin.nixosModules.catppuccin
      (roleModule host)
    ]
    ++ host.appModules;
  });

  azureArm = import ./azure-arm.nix;
  azureLabSettings = lib.importJSON "${azure-lab-settings}/settings.json";
  layout = import ./layout.nix;
  seedLayout = {
    inherit layout;
    accounts = forRoles (host: host.account.username);
    tunnels = forRoles (
      host:
      import ./tunnels.nix {
        role = host.name;
        azureLab = true;
        edgeEndpoint = layout.azure.linkEndpoint;
        mayzeeLanAddress = layout.azure.mayzee;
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
    host:
    nixpkgs-system.lib.nixosSystem {
      modules = [
        (roleModule host)
        (azurePlatform host)
        {
          documentation.enable = false;
          image.baseName = "${host.name}-azure-seed";
          virtualisation.diskSize = 4096;
        }
      ];
    };
in
{
  inherit azureArm nixosModules;
  nixosConfigurations = forRoles (
    host:
    nixpkgs-system.lib.nixosSystem {
      modules = [
        nixosModules.${host.name}
        sops-nix.nixosModules.sops
        (azurePlatform host)
        (import ./azure-services.nix {
          role = host.name;
          settingsPath = azure-lab-settings.outPath;
        })
        { homelab.azureRehearsal = azureLabSettings; }
      ];
    }
  );
  packages = {
    azure-homelab-arm = pkgs.writeText "azure-homelab.json" (builtins.toJSON azureArm);
    azure-seed-credentials = pkgs.writeShellApplication {
      name = "azure-seed-credentials";
      runtimeInputs = with pkgs; [
        python3
        wireguard-tools
        openssh
      ];
      text = ''
        exec python3 ${./prepare-seed.py} \
          ${pkgs.writeText "homelab-seed-layout.json" (builtins.toJSON seedLayout)} "$@"
      '';
    };
    azure-seeds = pkgs.linkFarm "azure-homelab-seeds" (
      map (host: {
        inherit (host) name;
        path = (azureSeed host).config.system.build.azureImage;
      }) roles
    );
  };
  devShells.azure-homelab = pkgs.mkShellNoCC {
    packages = with pkgs; [
      azure-cli
      azure-storage-azcopy
      libguestfs-with-appliance
      wireproxy
      sops
      ssh-to-age
    ];
  };
}
