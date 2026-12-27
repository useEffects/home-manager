{ lib, ... }:

let
  address = import ./address.nix;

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

  server = listen: routes: {
    inherit routes;
    listen = [ listen ];
    protocols = [
      "h1"
      "h2"
    ];
    automatic_https.disable_redirects = true;
  };
  forwardTo = port: [
    {
      handler = "reverse_proxy";
      upstreams = [ { dial = "127.0.0.1:${toString port}"; } ];
    }
  ];
in
{
  services.caddy = {
    enable = true;
    enableReload = false;
    # JSON rather than a Caddyfile: there, limiting the apps to the tailnet
    # address would also move the certificate checks to it, and the login server
    # needs its certificate before the tailnet exists.
    settings = {
      admin.disabled = true;
      logging.logs = {
        default.exclude = [ "http.stdlib" ];
        # Failed TLS handshakes, for the bans.
        handshakes = {
          level = "DEBUG";
          include = [ "http.stdlib" ];
        };
      };
      apps = {
        # Port 80 is closed, so certificates are checked through port 443.
        tls.automation.policies = [
          {
            issuers = [
              {
                module = "acme";
                challenges.http.disabled = true;
              }
            ];
          }
        ];
        http.servers = {
          # The only web server on the internet. Devices don't need Headscale's
          # admin API.
          login =
            server ":443" [
              {
                match = [
                  {
                    host = [ address.loginServer ];
                    not = [
                      {
                        path = [
                          "/api/*"
                          "/swagger*"
                        ];
                      }
                    ];
                  }
                ];
                handle = forwardTo 8080;
              }
              {
                handle = [
                  {
                    handler = "static_response";
                    status_code = 404;
                  }
                ];
              }
            ]
            // {
              logs = { };
            };
        }
        // lib.mapAttrs' (
          https: local:
          lib.nameValuePair "app-${https}" (
            server "${address.ipv4}:${https}" [
              {
                match = [ { host = [ address.domain ]; } ];
                handle = forwardTo local;
              }
            ]
          )
        ) webApps;
      };
    };
  };

  # Caddy starts before the server has its tailnet address.
  boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;

  networking.firewall = {
    allowedTCPPorts = [ 443 ];
    interfaces.tailscale0.allowedTCPPorts = map lib.toInt (lib.attrNames webApps);
  };
}
