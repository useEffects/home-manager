{ config, lib, ... }:

let
  address = import ./address.nix;
  inherit (import ../../users/aprilia) username;

  # HTTPS port on the tailnet and the local port of the app behind it.
  webApps = {
    "2283" = 2283; # Immich
    "3000" = 3000; # Gitea
    "3001" = 3001; # Uptime Kuma
    "4533" = 4533; # Navidrome
    "8081" = 8081; # Pi-hole
    "8222" = 8222; # Vaultwarden
    "8920" = 8096; # Jellyfin already holds 8096 on every address
  };
in
{
  services.tailscale = {
    enable = true;
    openFirewall = true;
    # Pi-hole answers the tailnet's DNS from this machine; using it here too
    # would leave the server without DNS whenever Pi-hole is down.
    extraSetFlags = [ "--accept-dns=false" ];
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

  systemd.services.tailscale-serve = {
    description = "Publish the web apps on the tailnet over HTTPS";
    after = [ "tailscaled.service" ];
    requires = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ config.services.tailscale.package ];
    script = ''
      tailscale serve reset
    ''
    + lib.concatStrings (
      lib.mapAttrsToList (https: local: ''
        tailscale serve --bg --https=${https} http://127.0.0.1:${toString local}
      '') webApps
    );
    # Fails until the server has joined a tailnet with HTTPS enabled.
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "1min";
      Restart = "on-failure";
      RestartSec = "30s";
    };
  };
}
