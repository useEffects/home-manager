{
  nixpkgs,
  nixpkgs-system,
  catppuccin,
  disko,
  sops-nix,
  ...
}:
let
  hosts = rec {
    homelab = [ ./homelab/system.nix ];
    homelab-identity = [ ./homelab-identity/system.nix ];
    homelab-recovery = homelab ++ [ ./homelab/recovery.nix ];
  };
in
nixpkgs.lib.mapAttrs (
  _: modules:
  nixpkgs-system.lib.nixosSystem {
    modules = [
      catppuccin.nixosModules.catppuccin
      disko.nixosModules.disko
      sops-nix.nixosModules.sops
    ]
    ++ modules;
  }
) hosts
