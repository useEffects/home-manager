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
    inputs:
    let
      system = "x86_64-linux";
      workstations = import ./hosts/workstations.nix { inherit inputs system; };
      legacyHomelab = import ./hosts/legacy-homelab.nix inputs;
      topology = import ./nixos/homelab-topology { inherit inputs system; };
    in
    {
      inherit (workstations) homeConfigurations;
      nixosModules = workstations.nixosModules // topology.nixosModules;
      nixosConfigurations =
        workstations.nixosConfigurations // legacyHomelab // topology.nixosConfigurations;
      packages.${system} = topology.packages // {
        lenovo-april-migration = workstations.homeConfigurations.lenovo.activationPackage;
      };
      devShells.${system} = topology.devShells;
      lib.azureHomelabArm = topology.azureArm;
    };
}
