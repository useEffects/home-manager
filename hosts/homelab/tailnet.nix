{ config, lib, ... }:

let
  address = import ./address.nix;
  inherit (import ../../users/aprilia) username;
in
{
  services.tailscale = {
    enable = true;
    openFirewall = true;
    disableUpstreamLogging = true;
  };

  networking.nftables.enable = true;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];
  networking.hosts.${address.ipv4} = [ address.domain ];

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      AllowUsers = [
        username
        config.services.gitea.user
      ];
      KbdInteractiveAuthentication = false;
      PasswordAuthentication = false;
      PermitRootLogin = lib.mkForce "no";
    };
  };
}
