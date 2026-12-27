{
  config,
  lib,
  ...
}:

let
  cfg = config.services.mayzee;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  addresses = import ./types.nix { inherit lib; };
  inherit (addresses)
    ipv4
    ipv4Cidr
    interfaceName
    runtimePath
    ;
  label = "[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?";
  hostnames = [
    "immich"
    "gitea"
    "jellyfin"
    "navidrome"
    "publish"
    "watch"
  ];
  port = toString cfg.backendPort;
  dnsWebPort = 8081;
  dnsWeb = toString dnsWebPort;
  appPort = {
    immich = config.services.immich.port;
    gitea = config.services.gitea.settings.server.HTTP_PORT;
    jellyfin = 8096;
    navidrome = config.services.navidrome.settings.Port;
  };
  reverseProxy = app: [
    {
      handler = "reverse_proxy";
      upstreams = [ { dial = "127.0.0.1:${toString appPort.${app}}"; } ];
    }
  ];
  jellyfinMedia = {
    path = [
      "/audio/*"
      "/videos/*"
      "/livetv/liverecordings/*"
      "/livetv/livestreamfiles/*"
    ];
  };
  jellyfinSession = lib.head (reverseProxy "jellyfin") // {
    rewrite = {
      method = "GET";
      uri = "/Users/Me";
    };
    headers.request.delete = [ "Range" ];
    handle_response = [
      {
        match.status_code = [ 2 ];
        routes = [ { handle = [ { handler = "vars"; } ]; } ];
      }
    ];
  };
  jellyfinAuthRoutes = [
    {
      group = "jellyfin-media-auth";
      match = [
        (
          jellyfinMedia
          // {
            query.api_key = [ "*" ];
            not = [ { header.Authorization = [ "*" ]; } ];
          }
        )
      ];
      # Native players can put the session in the stream URL instead of a header.
      handle = [
        (lib.recursiveUpdate jellyfinSession {
          headers.request.set.Authorization = [
            ''MediaBrowser Token="{http.request.uri.query.api_key}"''
          ];
        })
      ];
    }
    {
      group = "jellyfin-media-auth";
      match = [ jellyfinMedia ];
      handle = [ jellyfinSession ];
    }
  ];
  denyPaths = paths: {
    match = [ { path = paths; } ];
    handle = [
      {
        handler = "static_response";
        status_code = 404;
      }
    ];
    terminal = true;
  };
  hostRoute = app: handle: {
    match = [ { host = [ cfg.hostnames.${app} ]; } ];
    inherit handle;
    terminal = true;
  };
  privateDnsLan = ''iifname "${cfg.lanInterface}" ip saddr ${cfg.lanSubnet} ip daddr ${cfg.lanAddress}'';
  privateDnsAdmin = ''iifname "${cfg.adminInterface}" ip saddr ${cfg.adminPeerAddress} ip daddr ${cfg.adminAddress}'';
  backend = ''iifname "${cfg.appInterface}" ip saddr ${cfg.appPeerAddress} ip daddr ${cfg.appAddress}'';
  ice = ''iifname "${cfg.appInterface}" ip daddr ${cfg.appAddress} udp dport 8189'';
  allowedIngress = ''
    ${backend} tcp dport ${port} accept
    ${ice} accept
    ${privateDnsLan} tcp dport { 53, ${dnsWeb} } accept
    ${privateDnsLan} udp dport 53 accept
    ${privateDnsAdmin} tcp dport { 53, ${dnsWeb} } accept
    ${privateDnsAdmin} udp dport 53 accept
  '';
  wgUnits = iface: [
    "wireguard-${iface}.service"
    "wg-quick-${iface}.service"
  ];
in
{
  imports = [
    ../../nixos/rewind
    ./bootstrap.nix
    ./immich-queue.nix
  ];

  options.services.mayzee = {
    enable = mkEnableOption "Mayzee's private application backends";
    hostnames = lib.genAttrs hostnames (
      app:
      mkOption {
        type = types.strMatching "${label}(\\.${label})+";
        default = "${app}.homelab.test";
        description = "Public hostname for the Mayzee ${app} route.";
      }
    );
    appAddress = mkOption {
      type = ipv4;
      default = "172.29.41.2";
      description = "Mayzee's app WireGuard IPv4 address.";
    };
    appInterface = mkOption {
      type = interfaceName;
      default = "wg-app";
      description = "WireGuard interface receiving app traffic from Juniper.";
    };
    appPeerAddress = mkOption {
      type = ipv4;
      default = "172.29.41.1";
      description = "The only WireGuard peer allowed to reach the HTTP backend.";
    };
    backendPort = mkOption {
      type = types.port;
      default = 8080;
      description = "Internal HTTP port (Juniper terminates public TLS).";
    };
    adminAddress = mkOption {
      type = ipv4;
      default = "172.29.42.2";
      description = "Mayzee's admin WireGuard IPv4 address.";
    };
    adminInterface = mkOption {
      type = interfaceName;
      default = "wg-admin";
      description = "Private WireGuard interface for administration and DNS.";
    };
    adminPeerAddress = mkOption {
      type = ipv4;
      default = "172.29.42.3";
      description = "The WireGuard client authorized to use Pi-hole.";
    };
    lanAddress = mkOption {
      type = ipv4;
      default = "10.76.0.4";
      description = "Mayzee's IPv4 address on the shared lab LAN.";
    };
    lanSubnet = mkOption {
      type = ipv4Cidr;
      default = "10.76.0.0/24";
      description = "Lab subnet authorized to use Pi-hole.";
    };
    lanInterface = mkOption {
      type = interfaceName;
      default = "eth0";
      description = "Network interface on the LAN shared with Aprilia.";
    };
    mediaRoot = mkOption {
      type = runtimePath;
      default = "/srv/media";
      description = "Local media directory for movies, shows and music.";
    };
    secretsDirectory = mkOption {
      type = runtimePath;
      default = "/var/lib/homelab-secrets";
      description = "Directory for root-provisioned runtime credentials.";
    };
    piholeEnvironmentFile = mkOption {
      type = runtimePath;
      default = "${cfg.secretsDirectory}/pihole.env";
      description = "Runtime file setting FTLCONF_webserver_api_password.";
    };
    rewind = {
      iceHosts = mkOption {
        type = types.listOf ipv4;
        default = [ ];
        description = "Advertised WebRTC ICE IPv4 addresses; set to Juniper's public address on Azure.";
      };
      publisherEnvironmentFile = mkOption {
        type = runtimePath;
        default = "${cfg.secretsDirectory}/rewind-publisher.env";
        description = "Runtime file setting MTX_AUTHINTERNALUSERS_0_PASS.";
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = config.networking.nftables.enable && config.networking.firewall.enable;
        message = "Mayzee application isolation requires the nftables firewall.";
      }
      {
        assertion = lib.length (lib.unique (lib.attrValues cfg.hostnames)) == lib.length hostnames;
        message = "Mayzee requires a distinct public hostname per application route.";
      }
    ];

    services = {
      immich = {
        enable = true;
        host = "127.0.0.1";
        machine-learning.enable = false;
        settings.server.externalDomain = "https://${cfg.hostnames.immich}";
      };

      gitea = {
        enable = true;
        database.type = "postgres";
        settings = {
          actions.ENABLED = true;
          server = {
            HTTP_ADDR = "127.0.0.1";
            ROOT_URL = "https://${cfg.hostnames.gitea}/";
            DISABLE_SSH = true;
            SSH_CREATE_AUTHORIZED_KEYS_FILE = false;
            SSH_CREATE_AUTHORIZED_PRINCIPALS_FILE = false;
          };
          service.DISABLE_REGISTRATION = true;
          repository = {
            DEFAULT_PRIVATE = "private";
            FORCE_PRIVATE = true;
          };
          session.COOKIE_SECURE = true;
        };
      };

      jellyfin.enable = true;
      jellyfin.openFirewall = false;
      navidrome = {
        enable = true;
        settings = {
          Address = "127.0.0.1";
          MusicFolder = "${cfg.mediaRoot}/music";
        };
      };

      pihole-ftl = {
        enable = true;
        settings = {
          dns = {
            listeningMode = "NONE";
            upstreams = [
              "1.1.1.1"
              "9.9.9.9"
            ];
          };
          misc.dnsmasq_lines = [
            "bind-dynamic"
            "listen-address=127.0.0.1,${cfg.lanAddress},${cfg.adminAddress}"
          ];
        };
        lists = [
          {
            url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
            description = "StevenBlack: ads, trackers and malware";
          }
        ];
        queryLogDeleter.enable = true;
      };
      pihole-web = {
        enable = true;
        ports = [
          "127.0.0.1:${dnsWeb}"
          "${cfg.lanAddress}:${dnsWeb}"
          "${cfg.adminAddress}:${dnsWeb}"
        ];
      };

      homelabRewind = {
        enable = true;
        inherit (cfg.rewind) iceHosts publisherEnvironmentFile;
        watchOrigin = "https://${cfg.hostnames.watch}";
        publishOrigin = "https://${cfg.hostnames.publish}";
      };

      caddy = {
        enable = true;
        enableReload = false;
        settings = {
          admin.disabled = true;
          apps.http.servers.mayzee = {
            listen = [ "${cfg.appAddress}:${port}" ];
            protocols = [ "h1" ];
            automatic_https.disable = true;
            trusted_proxies = {
              source = "static";
              ranges = [ "${cfg.appPeerAddress}/32" ];
            };
            routes = [
              (hostRoute "immich" [
                {
                  handler = "subroute";
                  routes = [
                    (denyPaths [
                      "/api/auth/admin-sign-up"
                      "/api/auth/admin-sign-up/*"
                    ])
                    { handle = reverseProxy "immich"; }
                  ];
                }
              ])
              (hostRoute "gitea" (reverseProxy "gitea"))
              (hostRoute "jellyfin" [
                {
                  handler = "subroute";
                  routes = [
                    (denyPaths [
                      "/startup"
                      "/startup/*"
                    ])
                  ]
                  ++ jellyfinAuthRoutes
                  ++ [ { handle = reverseProxy "jellyfin"; } ];
                }
              ])
              (hostRoute "navidrome" [
                {
                  handler = "subroute";
                  routes = [
                    (denyPaths [
                      "/auth/createAdmin"
                      "/auth/createAdmin/*"
                      "/api/v1/auth/setup"
                      "/api/v1/auth/setup/*"
                    ])
                    { handle = reverseProxy "navidrome"; }
                  ];
                }
              ])
              (hostRoute "publish" config.services.homelabRewind.handlers.publish)
              (hostRoute "watch" config.services.homelabRewind.handlers.watch)
              {
                handle = [
                  {
                    handler = "static_response";
                    status_code = 404;
                  }
                ];
              }
            ];
          };
        };
      };
    };

    systemd.services = {
      caddy = {
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ] ++ wgUnits cfg.appInterface;
      };
      pihole-ftl = {
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ] ++ wgUnits cfg.adminInterface;
        serviceConfig.EnvironmentFile = cfg.piholeEnvironmentFile;
      };
      pihole-ftl-setup.startAt = "weekly";
    };

    systemd.tmpfiles.settings."10-mayzee-media" =
      lib.genAttrs
        [
          cfg.mediaRoot
          "${cfg.mediaRoot}/movies"
          "${cfg.mediaRoot}/shows"
          "${cfg.mediaRoot}/music"
        ]
        (_: {
          d = {
            user = "root";
            group = "users";
            mode = "0775";
          };
        });

    networking = {
      firewall.extraInputRules = allowedIngress;
      nftables.tables.mayzee-apps = {
        family = "inet";
        content = ''
          chain private_ingress {
            type filter hook input priority filter - 5; policy accept;
            iifname "lo" accept
            ${allowedIngress}
            tcp dport { 53, ${dnsWeb}, ${port}, ${toString appPort.jellyfin}, 8920 } drop
            udp dport { 53, 1900, 7359, 8189 } drop
          }
        '';
      };
    };
  };
}
