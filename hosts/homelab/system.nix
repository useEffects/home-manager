let
  user = import ../../users/may;
in
{
  imports = [
    ./apps.nix
    ./azure.nix
    ./bans.nix
    ./disk.nix
    ./dns.nix
    ./headscale.nix
    ./proxy.nix
    ./resources.nix
    ./secrets.nix
    ./tailnet.nix
    ./themes.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "homelab";

  users.users.${user.username} = {
    isNormalUser = true;
    home = user.homeDirectory;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOUWDUEC1PnKzoM7eqVSyJ+6tLpbsGvBPZUhLA8Vyo3Q homelab"
    ];
  };

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # nixos-rebuild copies unsigned builds here as the admin user.
      trusted-users = [ "@wheel" ];
    };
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
