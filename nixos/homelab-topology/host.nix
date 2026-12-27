{ role, username }:
{ lib, ... }:
{
  imports = [ (import ./network.nix { inherit role; }) ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  networking.hostName = role;
  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };
  security.sudo.wheelNeedsPassword = false;
  services.openssh = {
    enable = true;
    openFirewall = false;
    authorizedKeysFiles = [ "/var/lib/homelab-bootstrap/%u/authorized_keys" ];
    settings = {
      AllowUsers = [ username ];
      PermitRootLogin = lib.mkForce "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      username
    ];
  };
  time.timeZone = lib.mkDefault "Asia/Kolkata";
  i18n.defaultLocale = lib.mkDefault "en_GB.UTF-8";
  system.stateVersion = lib.mkDefault "26.11";
}
