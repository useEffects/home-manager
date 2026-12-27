{
  imports = [ ../../nixos/homelab-recovery ];

  services.identityRecovery = {
    receiverAddress = (import ./address.nix).ipv4;
    receiver = {
      enable = true;
      htpasswdFile = "/var/lib/identity-recovery/receiver.htpasswd";
    };
  };

  systemd.tmpfiles.settings."10-identity-recovery"."/var/lib/identity-recovery".d = {
    user = "root";
    group = "restic";
    mode = "0750";
  };
}
