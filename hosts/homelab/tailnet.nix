{ config, lib, ... }:

let
  address = import ./address.nix;
  inherit (import ../../users/may) username;
in
{
  services.tailscale = {
    enable = true;
    openFirewall = true;
    disableUpstreamLogging = true;
  };

  networking.nftables.enable = true;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 22 ];
  networking.hosts.${address.ipv4} = [
    address.domain
    address.identityDomain
  ];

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
