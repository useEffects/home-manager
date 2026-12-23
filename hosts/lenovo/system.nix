{ pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };
  boot.kernelPackages = pkgs.linuxPackages_latest;
  networking.hostName = "nixos";

  # Keep the working account and its password until the new login is verified.
  users.mutableUsers = true;
  users.users.april = {
    isNormalUser = true;
    description = "April";
    home = "/home/april";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };

  system.stateVersion = "26.11";
}
