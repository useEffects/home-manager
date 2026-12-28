{
  imports = [ ../../nixos/homelab-recovery ];

  services.identityRecovery = {
    receiverAddress = (import ../homelab/address.nix).ipv4;
    source = {
      enable = true;
      passwordFile = "/var/lib/homelab-identity/secrets/restic-password";
      environmentFile = "/var/lib/homelab-identity/secrets/restic.env";
    };
  };
}
