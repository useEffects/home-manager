{ config, lib, ... }:

let
  address = import ./address.nix;

  # Public HTTPS port and the local port of the app behind it.
  webApps = {
    "2283" = 12283; # Immich
    "3000" = 13000; # Gitea
    "3001" = 13001; # Uptime Kuma
    "4533" = 14533; # Navidrome
    "8081" = 18081; # Pi-hole
    "8222" = 18222; # Vaultwarden
    "8920" = 8096; # Jellyfin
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
  # The public listeners include loopback, so the backends need separate ports.
  services.immich.port = webApps."2283";
  services.gitea.settings.server.HTTP_PORT = webApps."3000";
  services.uptime-kuma.settings.PORT = toString webApps."3001";
  services.navidrome.settings.Port = webApps."4533";
  services.pihole-web.ports = [ "127.0.0.1:${toString webApps."8081"}" ];
  services.vaultwarden.config.ROCKET_PORT = webApps."8222";

  services.caddy = {
    enable = true;
    enableReload = false;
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
          # Devices log into Headscale here, but don't need its admin API.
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
          passkeys = server ":${toString address.identityPort}" [
            {
              match = [ { host = [ address.identityDomain ]; } ];
              handle = forwardTo config.services.pocket-id.settings.PORT;
            }
          ];
        }
        // lib.mapAttrs' (
          https: local:
          lib.nameValuePair "app-${https}" (
            server ":${https}" [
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

  networking.firewall.allowedTCPPorts = [ 443 ] ++ map lib.toInt (lib.attrNames webApps);
}
