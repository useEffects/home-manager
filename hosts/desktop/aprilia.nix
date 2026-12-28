{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.services.aprilia;
  octet = "(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])";
  ipv4 = types.strMatching "${octet}(\\.${octet}){3}";
  port = types.ints.between 1 65535;
  credentialFile = types.strMatching "/var/lib/homelab-secrets/[a-zA-Z0-9][a-zA-Z0-9._-]*";
  nixInstance = "aprilia_nix";
  mlInstance = "aprilia_ml";
  mlTraffic = "ip daddr ${cfg.apriliaAddress} tcp dport ${toString cfg.machineLearningPort}";
  drain = pkgs.writers.writePython3Bin "aprilia-immich-drain" { } (
    builtins.readFile ./immich-lease.py
  );

  runner =
    {
      name,
      tokenFile,
      timeout,
      packages,
      envs,
    }:
    {
      enable = true;
      inherit name tokenFile;
      url = cfg.giteaUrl;
      labels = [ "${name}:host" ];
      hostPackages = [
        pkgs.bash
        pkgs.coreutils
      ]
      ++ packages;
      settings = {
        runner = {
          capacity = 1;
          inherit timeout envs;
        };
        cache.enabled = false;
      };
    };

  isolateRunner =
    name:
    let
      unit = "gitea-runner-${name}";
      state = "/var/lib/${unit}";
    in
    {
      environment = lib.mapAttrs (_: lib.mkForce) {
        HOME = state;
        INSTANCE_DIR = state;
        TOKEN_HASH_FILE = "${state}/.token-hash";
        LABELS_FILE = "${state}/.labels";
      };
      serviceConfig = {
        # The upstream instances otherwise share a DynamicUser name and state parent.
        User = lib.mkForce unit;
        StateDirectory = lib.mkForce [ unit ];
        StateDirectoryMode = "0700";
        RuntimeDirectory = lib.mkForce unit;
        WorkingDirectory = lib.mkForce state;
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        UMask = "0077";
      };
    };
in
{
  options.services.aprilia = {
    enable = mkEnableOption "Aprilia's repository runners and private Immich ML runtime";
    giteaUrl = mkOption {
      type = types.strMatching "https?://[^[:space:]@?#]+";
      example = "https://gitea.example.com/";
      description = "Base URL of the Gitea instance reachable by both runners.";
    };
    apriliaAddress = mkOption {
      type = ipv4;
      default = "10.76.0.5";
      description = "Aprilia's private IPv4 address for Immich ML and lease traffic.";
    };
    mayzeeAddress = mkOption {
      type = ipv4;
      default = "10.76.0.4";
      description = "Mayzee's private IPv4 address, the only allowed Immich ML client.";
    };
    machineLearningPort = mkOption {
      type = port;
      default = 3003;
      description = "Private Immich ML TCP port. Set the same value on Mayzee.";
    };
    leasePort = mkOption {
      type = port;
      default = 8090;
      description = "Mayzee's private lease API TCP port.";
    };
    nixRunnerTokenFile = mkOption {
      type = credentialFile;
      default = "/var/lib/homelab-secrets/aprilia-nix-runner-token";
      description = "Runtime file containing the raw repository-scoped Gitea registration token for the Nix runner.";
    };
    mlRunnerTokenFile = mkOption {
      type = credentialFile;
      default = "/var/lib/homelab-secrets/aprilia-ml-runner-token";
      description = "Runtime file containing the raw repository-scoped Gitea registration token for the ML runner.";
    };
    leaseTokenFile = mkOption {
      type = credentialFile;
      default = "/var/lib/homelab-secrets/immich-lease-token";
      description = "Runtime file containing the raw Mayzee ML lease bearer token.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = config.nix.enable && config.nix.settings.sandbox == true;
        message = "Aprilia requires the host Nix daemon with build sandboxing enabled.";
      }
      {
        assertion = config.networking.firewall.enable && cfg.apriliaAddress != cfg.mayzeeAddress;
        message = "Aprilia requires the firewall and distinct Aprilia and Mayzee private addresses.";
      }
    ];

    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];

    services.gitea-actions-runner.instances = {
      ${nixInstance} = runner {
        name = "aprilia-nix";
        tokenFile = cfg.nixRunnerTokenFile;
        timeout = "2h5m";
        packages = [
          pkgs.gitMinimal
          config.nix.package
        ];
        envs.APRILIA_GITEA_URL = cfg.giteaUrl;
      };
      ${mlInstance} = runner {
        name = "aprilia-immich-ml";
        tokenFile = cfg.mlRunnerTokenFile;
        timeout = "65m";
        packages = [ drain ];
        envs = {
          APRILIA_ADDRESS = cfg.apriliaAddress;
          APRILIA_MAYZEE_ADDRESS = cfg.mayzeeAddress;
          APRILIA_LEASE_PORT = toString cfg.leasePort;
        };
      };
    };

    networking = {
      nftables.enable = true;
      firewall.extraInputRules = "ip saddr ${cfg.mayzeeAddress} ${mlTraffic} accept";
      nftables.tables.aprilia-immich-ml = {
        family = "ip";
        content = ''
          chain input {
            type filter hook input priority filter - 5; policy accept;
            ${mlTraffic} ip saddr != ${cfg.mayzeeAddress} drop
          }
        '';
      };
    };

    systemd.services = {
      "gitea-runner-${nixInstance}" = isolateRunner nixInstance // {
        requires = [ "nix-daemon.socket" ];
        after = [ "nix-daemon.socket" ];
      };
      "gitea-runner-${mlInstance}" = lib.recursiveUpdate (isolateRunner mlInstance) {
        serviceConfig.LoadCredential = [ "lease-token:${cfg.leaseTokenFile}" ];
      };

      immich-machine-learning = {
        description = "Private Immich machine learning for Mayzee";
        wants = [ "network-online.target" ];
        bindsTo = [ "nftables.service" ];
        after = [
          "network-online.target"
          "nftables.service"
        ];
        wantedBy = [ "multi-user.target" ];
        environment = {
          IMMICH_HOST = cfg.apriliaAddress;
          IMMICH_PORT = toString cfg.machineLearningPort;
          MACHINE_LEARNING_CACHE_FOLDER = "/var/cache/immich-machine-learning";
          XDG_CACHE_HOME = "/var/cache/immich-machine-learning";
        };
        serviceConfig = {
          ExecStart = lib.getExe pkgs.immich-ml;
          DynamicUser = true;
          CacheDirectory = "immich-machine-learning";
          CacheDirectoryMode = "0700";
          Restart = "on-failure";
          RestartSec = 3;
          ProtectHome = true;
          PrivateTmp = true;
          PrivateDevices = true;
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
          UMask = "0077";
        };
      };
    };
  };
}
