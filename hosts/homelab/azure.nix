{ lib, modulesPath, ... }:

{
  imports = [ (modulesPath + "/virtualisation/azure-common.nix") ];

  # NixOS is installed straight onto the disk, so Azure has nothing to
  # provision at boot. Its agent stays for `az vm run-command`, the way in when
  # Tailscale is down.
  services.cloud-init = {
    enable = lib.mkForce false;
    network.enable = lib.mkForce false;
  };
  services.waagent.settings.Provisioning.Enable = false;

  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 4;
    };
    efi.canTouchEfiVariables = false;
  };

  # A larger Azure disk is picked up at the next boot.
  boot.growPartition = true;
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
      autoResize = true;
    };
    "/boot" = {
      device = "/dev/disk/by-label/ESP";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
  };
  zramSwap.enable = true;
}
