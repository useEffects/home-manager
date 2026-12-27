let
  inherit (import ./address.nix) appInterface mayzeeAddress;
in
{
  imports = [ ../../nixos/homelab-recovery ];

  services.identityRecovery = {
    transport = "wireguard";
    wireguardInterface = appInterface;
    receiverAddress = mayzeeAddress;
    source = {
      enable = true;
      passwordFile = "/var/lib/homelab-secrets/restic-password";
      environmentFile = "/var/lib/homelab-secrets/restic.env";
    };
  };
  services.restic.backups.identity.initialize = true;
}
