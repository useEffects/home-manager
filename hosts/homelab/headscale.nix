{
  config,
  lib,
  ...
}:

let
  address = import ./address.nix;
  inherit (import ../../users/may) username;
in
{
  services.headscale = {
    enable = true;
    settings = {
      server_url = "https://${address.loginServer}";
      dns = {
        base_domain = "tailnet.internal";
        nameservers.global = [ address.ipv4 ];
        extra_records =
          map
            (name: {
              inherit name;
              type = "A";
              value = address.ipv4;
            })
            [
              address.domain
              address.identityDomain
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
          # Devices need the relay before they have DNS, which runs through the
          # tailnet.
          ipv4 = address.publicIpv4;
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

  systemd.services.headscale = {
    after = [ "postgresql.target" ];
    requires = [ "postgresql.target" ];
  };

  # Lets the admin add devices without sudo.
  services.headscale.settings.unix_socket_permission = "0770";
  users.users.${username}.extraGroups = [ config.services.headscale.group ];

  # The server is the first device of its own tailnet. It talks to Headscale
  # directly, so it can join before there is a certificate.
  services.tailscale = {
    authKeyFile = "/var/lib/tailscale/auth-key";
    extraUpFlags = [
      "--login-server=http://127.0.0.1:${toString config.services.headscale.port}"
      # Pi-hole answers the tailnet's DNS from this machine; using it here too
      # would leave the server without DNS whenever Pi-hole is down.
      "--accept-dns=false"
    ];
  };
  # Every boot creates a new key, so restarting the server is enough to let it
  # join again, should it ever drop out.
  systemd.services.tailscale-auth-key = {
    description = "Create the key that lets the server join its own tailnet";
    after = [
      "headscale.service"
      "tailscaled.service"
    ];
    before = [ "tailscaled-autoconnect.service" ];
    requiredBy = [ "tailscaled-autoconnect.service" ];
    serviceConfig =
      let
        headscale = lib.getExe config.services.headscale.package;
      in
      {
        Type = "oneshot";
        ExecStart = [
          # Fails when the user already exists.
          "-${headscale} users create ${username}"
          "${headscale} preauthkeys create --user 1"
        ];
        # Every command empties the file first, so only the key stays in it.
        StandardOutput = "truncate:${config.services.tailscale.authKeyFile}";
        # Headscale isn't ready for commands right after its start.
        Restart = "on-failure";
        RestartMode = "direct";
        RestartSec = "5s";
      };
  };
}
