{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.mayzee;
  queue = cfg.immichQueue;
  immich = config.services.immich;
  redis = config.services.redis.servers.immich;
  inherit (import ./types.nix { inherit lib; }) ipv4 runtimePath;
  mlUrl = "http://${queue.apriliaAddress}:${toString queue.mlPort}";
  port = toString queue.leasePort;
  gateUnit = "mayzee-immich-queue.service";
  source = pkgs.writeText "mayzee-immich-queue.cjs" (builtins.readFile ./immich-queue.cjs);
  command = "${lib.getExe pkgs.nodejs} ${source}";
  ingress = ''iifname "${cfg.lanInterface}" ip saddr ${queue.apriliaAddress} ip daddr ${cfg.lanAddress} tcp dport ${port} accept'';
in
{
  options.services.mayzee.immichQueue = {
    apriliaAddress = lib.mkOption {
      type = ipv4;
      default = "10.76.0.5";
      description = "Aprilia's lab LAN IPv4 for both ML inference and lease heartbeats.";
    };
    mlPort = lib.mkOption {
      type = lib.types.port;
      default = 3003;
      description = "Immich Machine Learning HTTP port on Aprilia.";
    };
    leasePort = lib.mkOption {
      type = lib.types.port;
      default = 8090;
      description = "Mayzee's LAN-only Immich lease port.";
    };
    leaseTokenFile = lib.mkOption {
      type = runtimePath;
      default = "${cfg.secretsDirectory}/immich-lease-token";
      description = "Root-readable file containing the dedicated Aprilia heartbeat bearer token.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = immich.package.version == "3.4.3";
        message = "Reverify Mayzee's Immich BullMQ queues and failure metrics before changing Immich 3.4.3.";
      }
      {
        assertion =
          immich.redis.enable
          && immich.redis.host == redis.unixSocket
          && immich.redis.port == 0
          && (immich.environment.REDIS_SOCKET or null) == toString redis.unixSocket
          && (immich.environment.REDIS_DBINDEX or "0") == "0"
          && !(immich.environment ? REDIS_URL)
          && immich.secretsFile == null;
        message = "Mayzee's queue gate and Immich must use the same local Redis Unix socket and DB 0.";
      }
    ];

    services.immich = {
      settings.machineLearning = {
        enabled = true;
        urls = [ mlUrl ];
      };
      environment = {
        IMMICH_TELEMETRY_INCLUDE = "job";
        IMMICH_API_METRICS_PORT = "12281";
        IMMICH_MICROSERVICES_METRICS_PORT = "8082";
      };
    };
    services.redis.servers.immich.appendOnly = true;

    systemd.services = {
      redis-immich.upholds = [ gateUnit ];
      immich-server = {
        bindsTo = [
          gateUnit
          "redis-immich.service"
        ];
        after = [
          gateUnit
          "redis-immich.service"
        ];
      };
      mayzee-immich-queue = {
        description = "Fail-closed Immich ML queue lease for Aprilia";
        bindsTo = [ "redis-immich.service" ];
        requires = [ "nftables.service" ];
        wants = [ "network-online.target" ];
        after = [
          "redis-immich.service"
          "nftables.service"
          "network-online.target"
        ];
        upholds = [ "immich-server.service" ];
        environment = {
          BULLMQ_MODULE = "${immich.package}/lib/node_modules/immich/node_modules/bullmq";
          REDIS_SOCKET = immich.redis.host;
          ML_URL = mlUrl;
          METRICS_URL = "http://127.0.0.1:8082/metrics";
          LEASE_HOST = cfg.lanAddress;
          LEASE_PORT = port;
        };
        serviceConfig = {
          Type = "exec";
          DynamicUser = true;
          SupplementaryGroups = [ redis.group ];
          ExecStartPre = "${command} pause";
          ExecStart = command;
          ExecStopPost = "${command} pause";
          LoadCredential = "lease-token:${queue.leaseTokenFile}";
          TimeoutStartSec = "15s";
          TimeoutStopSec = "10s";
          Restart = "on-failure";
          RestartSec = "3s";
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          RestrictAddressFamilies = [
            "AF_UNIX"
            "AF_INET"
            "AF_INET6"
          ];
          IPAddressDeny = "any";
          IPAddressAllow = [
            "localhost"
            "${queue.apriliaAddress}/32"
          ];
        };
      };
    };

    networking.firewall.extraInputRules = ''
      ${ingress}
    '';
    networking.nftables.tables.mayzee-lease = {
      family = "inet";
      content = ''
        chain input {
          type filter hook input priority filter - 5; policy accept;
          ${ingress}
          tcp dport ${port} drop
        }
      '';
    };
  };
}
