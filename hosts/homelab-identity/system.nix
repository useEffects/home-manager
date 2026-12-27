{
  config,
  lib,
  ...
}:

let
  inherit (import ../../users/may) username homeDirectory;
in
{
  imports = [
    ../homelab/azure.nix
    ../homelab/disk.nix
    ./apps.nix
    ./recovery.nix
    ./resources.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "homelab-identity";

  # The blank disk may be installed while attached to the existing homelab.
  disko.devices.disk.os.content.partitions = {
    esp.label = "homelab-identity-esp";
    root.label = "homelab-identity-root";
  };

  users.users.${username} = {
    isNormalUser = true;
    home = homeDirectory;
    extraGroups = [ "wheel" ];
  };
  security.sudo.wheelNeedsPassword = false;

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      AllowUsers = [ username ];
      KbdInteractiveAuthentication = false;
      PasswordAuthentication = false;
      PermitRootLogin = lib.mkForce "no";
    };
  };

  services.tailscale = {
    enable = true;
    openFirewall = true;
    disableUpstreamLogging = true;
  };
  networking.nftables.enable = true;
  networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 22 ];

  nix = {
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_GB.UTF-8";
  system.stateVersion = "26.11";
}
