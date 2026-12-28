{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.juniper;
  inherit (cfg) appHosts;
  inherit (import ./address.nix)
    appInterface
    adminInterface
    mayzeeAddress
    mayzeePort
    ;
  pocketIdUser = config.services.pocket-id.user;
  secretsDir = "/var/lib/homelab-secrets";
  allHosts = lib.attrValues appHosts;
  mayzeeUpstream = "${mayzeeAddress}:${toString mayzeePort}";
  local = port: "127.0.0.1:${toString port}";

  notFound = {
    handler = "static_response";
    status_code = 404;
  };
  site = host: upstream: privatePaths: {
    match = [ { host = [ host ]; } ];
    handle = [
      {
        handler = "subroute";
        routes =
          lib.optional (!cfg.publicHttps || privatePaths != [ ]) {
            match = lib.singleton (
              {
                not = [
                  {
                    remote_ip.ranges = [
                      "127.0.0.1"
                      "::1"
                    ]
                    ++ cfg.adminClientAddresses;
                  }
                ];
              }
              // lib.optionalAttrs cfg.publicHttps { path = privatePaths; }
            );
            handle = [ notFound ];
          }
          ++ [
            {
              handle = [
                {
                  handler = "reverse_proxy";
                  upstreams = [ { dial = upstream; } ];
                  headers.request = {
                    delete = [ "Forwarded" ];
                    set."X-Real-Ip" = [ "{http.request.remote.host}" ];
                  };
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
  assertions = [
    {
      assertion = lib.length (lib.unique allHosts) == lib.length allHosts;
      message = "Juniper's application hostnames must be distinct.";
    }
    {
      assertion = cfg.publicHttps -> lib.all (host: !lib.hasSuffix ".test" host) allHosts;
      message = "Set every Juniper application hostname to a public DNS name before enabling publicHttps.";
    }
    {
      assertion = config.networking.nftables.enable && config.networking.firewall.enable;
      message = "Juniper's edge requires nftables and the NixOS firewall.";
    }
  ];

  systemd.tmpfiles.settings."10-juniper".${secretsDir}.d = {
    user = "root";
    group = "root";
    mode = "0700";
  };

  services = {
    pocket-id = {
      enable = true;
      credentials.ENCRYPTION_KEY = "${secretsDir}/pocket-id-encryption-key";
      settings = {
        APP_URL = "https://${appHosts.pocket-id}";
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
      domain = appHosts.vaultwarden;
      config = {
        ROCKET_ADDRESS = "127.0.0.1";
        ROCKET_PORT = 8222;
        SIGNUPS_ALLOWED = false;
        IP_HEADER = "X-Real-IP";
        IP_HEADER_TRUSTED_PROXIES = "127.0.0.1";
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
              issuers = lib.singleton (
                if cfg.publicHttps then
                  {
                    module = "acme";
                    challenges.http.disabled = true;
                  }
                  // lib.optionalAttrs (config.services.caddy.acmeCA != null) {
                    ca = config.services.caddy.acmeCA;
                  }
                else
                  { module = "internal"; }
              );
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
              (site appHosts.pocket-id (local config.services.pocket-id.settings.PORT) [
                "/setup*"
                "/signup/setup*"
                "/api/signup/setup*"
              ])
              (site appHosts.vaultwarden (local config.services.vaultwarden.config.ROCKET_PORT) [ "/admin*" ])
            ]
            ++ lib.optional config.services.gatus.enable (
              site appHosts.status (local config.services.gatus.settings.web.port) [
                "/api/v1/endpoints/*/external*"
              ]
            )
            ++ map (app: site appHosts.${app} mayzeeUpstream [ ]) [
              "immich"
              "gitea"
              "jellyfin"
              "navidrome"
              "publish"
              "watch"
            ]
            ++ [ { handle = [ notFound ]; } ];
          };
        };
      };
    };

    fail2ban = {
      enable = true;
      ignoreIP = cfg.adminClientAddresses;
      jails.sshd.enabled = lib.mkDefault false;
      jails.juniper-vaultwarden = {
        filter.Definition = {
          journalmatch = "_SYSTEMD_UNIT=vaultwarden.service";
          failregex = ''^\s*(?:\S+ )?vaultwarden(?:\[\d+\])?: \[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d+\]\[vaultwarden::api::identity\]\[ERROR\] Username or password is incorrect\. Try again\. IP: <ADDR>\. Username: [^\r\n]*$'';
        };
        settings = {
          usedns = "no";
          port = "443";
          protocol = "tcp";
          maxretry = 5;
          findtime = "10m";
          bantime = "30m";
        };
      };
    };
  };

  systemd.services = {
    caddy = {
      requires = [ "nftables.service" ];
      after = [ "nftables.service" ];
    };
    pocket-id = {
      after = [ "postgresql.target" ];
      requires = [ "postgresql.target" ];
    };
    vaultwarden = {
      environment.ADMIN_TOKEN_FILE = "%d/admin-token";
      serviceConfig = {
        LoadCredential = "admin-token:${secretsDir}/vaultwarden-admin-token";
        SyslogIdentifier = "vaultwarden";
      };
    };
  };

  networking.firewall = {
    allowedTCPPorts = lib.optional cfg.publicHttps 443;
    interfaces.${adminInterface}.allowedTCPPorts = [ 443 ];
  };

  networking.nftables.tables.juniper-edge = {
    family = "inet";
    content = ''
      chain output {
        type filter hook output priority filter; policy accept;
        oifname != "${appInterface}" ip daddr ${mayzeeAddress} tcp dport ${toString mayzeePort} drop
      }
      chain input {
        type filter hook input priority filter; policy accept;
        iifname != "lo" ip saddr 127.0.0.0/8 tcp dport 443 drop
        iifname != "lo" ip6 saddr ::1 tcp dport 443 drop
        ${lib.optionalString (cfg.adminClientAddresses != [ ]) ''
          iifname != "${adminInterface}" ip saddr { ${lib.concatStringsSep ", " cfg.adminClientAddresses} } tcp dport 443 drop
        ''}
      }
    '';
  };
}
