{
  config,
  lib,
  pkgs,
  ...
}:

let
  address = import ./address.nix;
  viewerPort = 8445;
  publisherPort = 8446;
  icePort = 8189;
  ingestHttp = "127.0.0.1:8889";
  ingestRtsp = "127.0.0.1:8554";
  playbackHttp = "127.0.0.1:8888";
  playbackRtspPort = 8555;
  playbackRtsp = "127.0.0.1:${toString playbackRtspPort}";
  cacheDirectory = "rewind";
  hlsDirectory = "/var/cache/${cacheDirectory}";
  clearHlsCache = pkgs.writeText "rewind-tmpfiles.conf" ''
    R ${hlsDirectory}/live - - - -
  '';
  # Select MediaMTX's shared HLS session on loopback, not viewer authentication.
  hlsProxyToken = "rewind-loopback-proxy";
  publisherSecret = "logins/rewind-publisher";
  streamId = "[0-9a-f]{32}";
  streamPath = "live/${streamId}";
  mediamtx = lib.getExe pkgs.mediamtx;

  hlsJs = pkgs.fetchzip {
    url = "https://registry.npmjs.org/hls.js/-/hls.js-1.7.5.tgz";
    hash = "sha256-7ObVp2Fgq4n/KmB3+aKNVXHS5Y695OxVz6n7GKECVkQ=";
  };
  webRoot = pkgs.linkFarm "homelab-rewind" (
    map
      (name: {
        inherit name;
        path = ./rewind + "/${name}";
      })
      [
        "watch.html"
        "publish.html"
        "player.css"
        "player.js"
        "camera.js"
      ]
    ++ [
      {
        name = "hls.min.js";
        path = "${hlsJs}/dist/hls.min.js";
      }
    ]
  );

  route = match: handle: {
    match = [ match ];
    inherit handle;
    terminal = true;
  };
  serve = {
    handler = "file_server";
    root = "${webRoot}";
  };
  page =
    match: name:
    route match [
      {
        handler = "rewrite";
        uri = "/${name}";
      }
      serve
    ];
  proxy = dial: {
    handler = "reverse_proxy";
    upstreams = [ { inherit dial; } ];
  };
  notFound = {
    handle = [
      {
        handler = "static_response";
        status_code = 404;
      }
    ];
  };
  site = port: permissions: routes: {
    listen = [ ":${toString port}" ];
    protocols = [
      "h1"
      "h2"
    ];
    automatic_https.disable_redirects = true;
    routes = [
      (route { host = [ address.domain ]; } [
        {
          handler = "headers";
          response = {
            deferred = true;
            set = {
              "Cache-Control" = [ "no-store" ];
              "Referrer-Policy" = [ "no-referrer" ];
              "X-Content-Type-Options" = [ "nosniff" ];
              "Permissions-Policy" = [ permissions ];
              "Content-Security-Policy" = [
                "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; media-src 'self' blob:; worker-src blob:; base-uri 'none'; frame-ancestors 'none'; form-action 'none'"
              ];
            };
          };
        }
        {
          handler = "subroute";
          routes = routes ++ [ notFound ];
        }
      ])
      notFound
    ];
  };

  localPermissions = paths: {
    user = "any";
    ips = [ "127.0.0.1" ];
    permissions = paths;
  };
  mediaSettings = {
    api = false;
    metrics = false;
    pprof = false;
    rtmp = false;
    srt = false;
    moq = false;
    playback = false;
    rtspTransports = [ "tcp" ];
    pathDefaults = {
      record = false;
      overridePublisher = false;
    };
  };
  # The hook expands MTX_QUERY into an argv value after parsing the command.
  # It is the random ID issued by the publishing page, not a shell command.
  repack = lib.escapeShellArgs [
    (lib.getExe pkgs.ffmpeg-headless)
    "-nostdin"
    "-loglevel"
    "warning"
    "-rtsp_transport"
    "tcp"
    "-i"
    "rtsp://${ingestRtsp}/camera"
    "-map"
    "0:v:0"
    "-map"
    "0:a:0?"
    "-c:v"
    "copy"
    "-c:a"
    "aac"
    "-b:a"
    "128k"
    "-f"
    "rtsp"
    "-rtsp_transport"
    "tcp"
    "rtsp://${playbackRtsp}/live/$MTX_QUERY"
  ];
  ingestConfig = (pkgs.formats.yaml_1_2 { }).generate "rewind-ingest.yaml" (
    mediaSettings
    // {
      rtspAddress = ingestRtsp;
      hls = false;
      webrtcAddress = ingestHttp;
      # Azure NATs the public IP to the VM's local address.
      webrtcLocalUDPAddress = "0.0.0.0:${toString icePort}";
      webrtcIPsFromInterfaces = false;
      webrtcAdditionalHosts = [
        address.publicIpv4
        address.ipv4
      ];
      webrtcAllowOrigins = [ "https://${address.domain}:${toString publisherPort}" ];
      authInternalUsers = [
        {
          user = "publisher";
          # No input can hash to this length. SOPS overrides it only at runtime.
          pass = "sha256:disabled";
          ips = [ "127.0.0.1" ];
          permissions = [
            {
              action = "publish";
              path = "camera";
            }
          ];
        }
        (localPermissions [
          {
            action = "read";
            path = "camera";
          }
        ])
      ];
      paths.camera = {
        source = "publisher";
        runOnOnline = repack;
        runOnOnlineRestart = true;
      };
    }
  );
in
{
  sops.secrets.${publisherSecret} = { };
  sops.templates."rewind-ingest.env" = {
    content = "MTX_AUTHINTERNALUSERS_0_PASS=${config.sops.placeholder.${publisherSecret}}";
    restartUnits = [ "rewind-ingest.service" ];
  };

  services.mediamtx = {
    enable = true;
    settings = mediaSettings // {
      rtspAddress = playbackRtsp;
      webrtc = false;
      hlsAddress = playbackHttp;
      hlsAllowOrigins = [ "https://${address.domain}:${toString viewerPort}" ];
      authInternalUsers = [
        (localPermissions (
          map
            (action: {
              inherit action;
              path = "~^${streamPath}$";
            })
            [
              "read"
              "publish"
            ]
        ))
      ];
      hlsAlwaysRemux = true;
      hlsVariant = "fmp4";
      # The shared session closes with the muxer instead of draining for 30s.
      hlsCDNSecret = hlsProxyToken;
      hlsSegmentCount = 3600;
      # Browser keyframes are usually about two seconds apart, not exactly two.
      hlsSegmentDuration = "1s";
      hlsSegmentMaxSize = "4M";
      inherit hlsDirectory;
      paths."~^${streamPath}$".source = "publisher";
    };
  };

  users.groups.rewind-ingest = { };
  users.users.rewind-ingest = {
    isSystemUser = true;
    group = "rewind-ingest";
  };

  systemd.services = {
    mediamtx = {
      after = [ "nftables.service" ];
      requires = [ "nftables.service" ];
      serviceConfig = {
        CacheDirectory = cacheDirectory;
        CacheDirectoryMode = "0700";
        ExecStartPre = "${lib.getExe' pkgs.systemd "systemd-tmpfiles"} --remove ${clearHlsCache}";
        MemoryHigh = "384M";
        MemoryMax = "512M";
      };
    };
    rewind-ingest = {
      description = "Homelab camera WHIP ingest";
      wantedBy = [ "multi-user.target" ];
      after = [ "mediamtx.service" ];
      requires = [ "mediamtx.service" ];
      serviceConfig = {
        User = "rewind-ingest";
        Group = "rewind-ingest";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        EnvironmentFile = config.sops.templates."rewind-ingest.env".path;
        ExecStart = "${mediamtx} ${ingestConfig}";
        Restart = "on-failure";
        MemoryHigh = "256M";
        MemoryMax = "384M";
        CPUQuota = "100%";
      };
    };
  };

  # Normal muxer shutdown removes the media but leaves init files and playlists.
  systemd.tmpfiles.settings."10-rewind"."/var/cache/private/${cacheDirectory}/live".e.age = "1d";

  networking.nftables = {
    # Only the ingest service's FFmpeg process can publish to the DVR.
    tables.rewind = {
      family = "inet";
      content = ''
        chain output {
          type filter hook output priority filter; policy accept;
          ip daddr 127.0.0.1 tcp dport ${toString playbackRtspPort} meta skuid != "rewind-ingest" reject
        }
      '';
    };
    # The runtime user is absent in the isolated NixOS ruleset check.
    preCheckRuleset = ''
      sed -i 's/meta skuid != "rewind-ingest"/meta skuid != 1/' ruleset.conf
    '';
  };
  networking.firewall = {
    allowedTCPPorts = [
      viewerPort
      publisherPort
    ];
    allowedUDPPorts = [ icePort ];
  };

  services.caddy.settings.apps.http.servers = {
    rewind = site viewerPort "camera=(), microphone=()" [
      (page { path_regexp.pattern = "^/watch/${streamId}/?$"; } "watch.html")
      (route {
        path = [
          "/player.css"
          "/player.js"
          "/hls.min.js"
        ];
      } [ serve ])
      (route
        {
          method = [
            "GET"
            "HEAD"
          ];
          path_regexp.pattern = "^/${streamPath}/[A-Za-z0-9_-]+[.](m3u8|mp4)$";
        }
        [
          (
            proxy playbackHttp
            // {
              headers.request.set.Authorization = [ "Bearer ${hlsProxyToken}" ];
            }
          )
        ]
      )
    ];
    rewind-publish = site publisherPort "camera=(self), microphone=(self)" [
      (page { path = [ "/" ]; } "publish.html")
      (route {
        path = [
          "/player.css"
          "/camera.js"
        ];
      } [ serve ])
      (route {
        method = [ "POST" ];
        path = [ "/camera/whip" ];
        expression = ''{http.request.uri.query}.matches("^${streamId}$")'';
      } [ (proxy ingestHttp) ])
      (route {
        method = [ "DELETE" ];
        path_regexp.pattern = "^/camera/whip/[0-9a-f-]{36}$";
      } [ (proxy ingestHttp) ])
    ];
  };
}
