{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.identity;
  dnsName = lib.types.strMatching "[a-z0-9]([a-z0-9-]*[a-z0-9])?([.][a-z0-9]([a-z0-9-]*[a-z0-9])?)+";
  appHosts = [
    cfg.pocketIdHost
    cfg.vaultwardenHost
  ]
  ++ lib.optional (cfg.statusHost != null) cfg.statusHost;
  pocketIdUser = config.services.pocket-id.user;
  secretsDir = "/var/lib/homelab-identity/secrets";

  notFound = {
    handler = "static_response";
    status_code = 404;
  };
  site = host: privatePaths: port: {
    match = [ { host = [ host ]; } ];
    handle = [
      {
        handler = "subroute";
        routes =
          lib.optional cfg.publicApps {
            match = [ { path = privatePaths; } ];
            handle = [ notFound ];
          }
          ++ [
            {
              handle = [
                {
                  handler = "reverse_proxy";
                  upstreams = [ { dial = "127.0.0.1:${toString port}"; } ];
                }
              ];
            }
          ];
      }
    ];
    terminal = true;
  };
in
{
  imports = [ ./status.nix ];

  options.homelab.identity = {
    pocketIdHost = lib.mkOption {
      type = dnsName;
      default = "pocket-id.homelab-identity.test";
      description = "Stable hostname for Pocket ID's HTTPS origin and passkeys.";
    };
    vaultwardenHost = lib.mkOption {
      type = dnsName;
      default = "vaultwarden.homelab-identity.test";
      description = "Stable hostname for the Vaultwarden HTTPS origin.";
    };
    statusHost = lib.mkOption {
      type = lib.types.nullOr dnsName;
      default = null;
      description = "HTTPS hostname for Gatus. Leave unset to disable the status page.";
    };
    publicApps = lib.mkEnableOption "public identity HTTPS with ACME certificates after private onboarding";
  };

  config = {
    assertions = [
      {
        assertion = lib.length (lib.unique appHosts) == lib.length appHosts;
        message = "Pocket ID, Vaultwarden, and Gatus need distinct HTTPS hostnames.";
      }
      {
        assertion = cfg.publicApps -> lib.all (host: !lib.hasSuffix ".test" host) appHosts;
        message = "Set every enabled app hostname to a public DNS name before enabling public HTTPS.";
      }
    ];

    systemd.tmpfiles.settings."10-homelab-identity".${secretsDir}.d = {
      user = "root";
      group = "root";
      mode = "0700";
    };

    services = {
      pocket-id = {
        enable = true;
        credentials.ENCRYPTION_KEY = "${secretsDir}/pocket-id-encryption-key";
        settings = {
          APP_URL = "https://${cfg.pocketIdHost}";
          HOST = "127.0.0.1";
          PORT = 1411;
          DB_CONNECTION_STRING = "postgresql:///${pocketIdUser}?host=/run/postgresql&sslmode=disable";
          FILE_BACKEND = "database";
          TRUST_PROXY = true;
          ANALYTICS_DISABLED = true;
          VERSION_CHECK_DISABLED = true;
        };
      };

      vaultwarden = {
        enable = true;
        dbBackend = "postgresql";
        configurePostgres = true;
        domain = cfg.vaultwardenHost;
        config = {
          ROCKET_ADDRESS = "127.0.0.1";
          ROCKET_PORT = 8222;
          SIGNUPS_ALLOWED = false;
        };
      };

      postgresql = {
        enable = true;
        package = pkgs.postgresql_18;
        enableTCPIP = false;
        settings.listen_addresses = lib.mkForce "";
        ensureDatabases = [ pocketIdUser ];
        ensureUsers = [
          {
            name = pocketIdUser;
            ensureDBOwnership = true;
          }
        ];
      };

      caddy = {
        enable = true;
        enableReload = false;
        settings = {
          admin.disabled = true;
          apps = {
            pki.certificate_authorities.local.install_trust = false;
            tls.automation.policies = [
              {
                issuers =
                  if cfg.publicApps then
                    [
                      {
                        module = "acme";
                        challenges.http.disabled = true;
                      }
                    ]
                  else
                    [ { module = "internal"; } ];
              }
            ];
            http.servers.https = {
              listen = [ ":443" ];
              protocols = [
                "h1"
                "h2"
              ];
              automatic_https.disable_redirects = true;
              routes = [
                (site cfg.pocketIdHost [
                  "/setup*"
                  "/signup/setup*"
                  "/api/signup/setup*"
                ] config.services.pocket-id.settings.PORT)
                (site cfg.vaultwardenHost [ "/admin*" ] config.services.vaultwarden.config.ROCKET_PORT)
              ]
              ++ lib.optional (cfg.statusHost != null) (
                site cfg.statusHost [ "/api/v1/endpoints/*/external" ] config.services.gatus.settings.web.port
              )
              ++ [ { handle = [ notFound ]; } ];
            };
          };
        };
      };
    };

    systemd.services = {
      pocket-id = {
        after = [ "postgresql.target" ];
        requires = [ "postgresql.target" ];
      };
      vaultwarden = {
        environment.ADMIN_TOKEN_FILE = "%d/admin-token";
        serviceConfig.LoadCredential = "admin-token:${secretsDir}/vaultwarden-admin-token";
      };
    };

    networking.firewall.allowedTCPPorts = lib.optional cfg.publicApps 443;
    networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 443 ];
  };
}
