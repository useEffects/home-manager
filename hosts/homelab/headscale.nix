{
  config,
  lib,
  pkgs,
  ...
}:

let
  address = import ./address.nix;
  inherit (import ../../users/aprilia) username;
in
{
  services.headscale = {
    enable = true;
    settings = {
      server_url = "https://${address.loginServer}";
      dns = {
        base_domain = "tailnet.internal";
        nameservers.global = [ address.ipv4 ];
        extra_records = [
          {
            name = address.domain;
            type = "A";
            value = address.ipv4;
          }
        ];
      };
      # Devices that can't connect directly are relayed by this server instead of
      # Tailscale's.
      derp = {
        urls = [ ];
        server = {
          enabled = true;
          region_id = 999;
          region_code = "homelab";
          region_name = "Homelab";
          stun_listen_addr = "0.0.0.0:3478";
        };
      };
      # Upstream recommends SQLite and keeps PostgreSQL in maintenance mode.
      database = {
        type = "postgres";
        postgres = {
          host = "/run/postgresql";
          name = "headscale";
          user = "headscale";
        };
      };
    };
  };
  services.postgresql = {
    ensureDatabases = [ "headscale" ];
    ensureUsers = [
      {
        name = "headscale";
        ensureDBOwnership = true;
      }
    ];
  };
  networking.firewall.allowedUDPPorts = [ 3478 ];

  # Devices must find the relay without DNS, because their DNS runs through the
  # tailnet.
  systemd.services.headscale = {
    after = [ "postgresql.target" ];
    requires = [ "postgresql.target" ];
    path = [ pkgs.getent ];
    script = lib.mkBefore ''
      record=$(getent ahostsv4 ${address.loginServer})
      export HEADSCALE_DERP_SERVER_IPV4=''${record%% *}
    '';
  };

  # Lets the admin add devices without sudo.
  services.headscale.settings.unix_socket_permission = "0770";
  users.users.${username}.extraGroups = [ config.services.headscale.group ];

  systemd.services.join-tailnet = {
    description = "Join the tailnet as its first device";
    after = [
      "headscale.service"
      "tailscaled.service"
    ];
    requires = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [
      config.services.headscale.package
      config.services.tailscale.package
      pkgs.jq
    ];
    script = ''
      nodes=$(headscale nodes list -o json)
      if [ "$(jq length <<< "$nodes")" -gt 0 ]; then
        exit
      fi
      users=$(headscale users list -o json)
      if [ "$(jq length <<< "$users")" = 0 ]; then
        headscale users create ${username}
      fi
      key=$(headscale preauthkeys create --user 1)
      # Pi-hole answers the tailnet's DNS from this machine; using it here too
      # would leave the server without DNS whenever Pi-hole is down.
      tailscale up --login-server=https://${address.loginServer} \
        --auth-key="$key" --accept-dns=false --timeout=10m
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };
}
