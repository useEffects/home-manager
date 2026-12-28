{ pkgs, ... }:

{
  imports = [
    ../../nixos/plasma
    ./cooling.nix
    ./hardware-configuration.nix
    ./lid.nix
    ./wifi.nix
  ];

  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelParams = [ "zswap.enabled=0" ];
  networking.hostName = "nixos";

  zramSwap = {
    enable = true;
    memoryPercent = 100;
    memoryMax = 4 * 1024 * 1024 * 1024;
    priority = 100;
  };

  swapDevices = [
    {
      device = "/var/swapfile";
      size = 32 * 1024;
      priority = 10;
    }
  ];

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
