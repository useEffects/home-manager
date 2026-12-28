{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.identityRecovery;
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    types
    ;
  octet = "(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])";
  tailnetAddress = "100\\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\\.${octet}\\.${octet}";
  wireguardAddress = "(10\\.${octet}|172\\.(1[6-9]|2[0-9]|3[01])|192\\.168)\\.${octet}\\.${octet}";
  runtimePath = types.addCheck (types.strMatching "/[^[:space:]]+") (
    path: !lib.hasPrefix "${builtins.storeDir}/" path
  );
  useWireGuard = cfg.transport == "wireguard";
  interface = if useWireGuard then cfg.wireguardInterface else "tailscale0";
  networkUnit = if useWireGuard then "network-online.target" else "tailscaled.service";

  databases = [
    "pocket-id"
    "vaultwarden"
  ];
  dumpUnits = map (db: "postgresqlBackup-${db}.service") databases;
  dumpDir = toString config.services.postgresqlBackup.location;
  dumps = map (db: "${dumpDir}/${db}.sql") databases;
  pocketId = config.services.pocket-id;
  vaultwarden = config.services.vaultwarden;
  vaultDir = cfg.source.vaultwardenDataDir;
  keyPath = "/run/credentials/restic-backups-identity.service/pocket-id-encryption-key";
  address = "${cfg.receiverAddress}:${toString cfg.port}";
  receiverMatch = "ip daddr ${cfg.receiverAddress} tcp dport ${toString cfg.port}";
in
{
  options.services.identityRecovery = {
    transport = mkOption {
      type = types.enum [
        "tailnet"
        "wireguard"
      ];
      default = "tailnet";
      description = "Private transport for Restic. Set the same value on both hosts.";
    };

    wireguardInterface = mkOption {
      type = types.strMatching "[a-zA-Z0-9][a-zA-Z0-9_.-]{0,14}";
      default = "wg-app";
      description = "Existing WireGuard interface to carry Restic when transport is wireguard.";
    };

    receiverAddress = mkOption {
      type = types.strMatching "${octet}\\.${octet}\\.${octet}\\.${octet}";
      example = "100.64.0.1";
      description = "The receiver's literal Headscale IPv4 or private WireGuard IPv4. Set the same value on both hosts.";
    };

    port = mkOption {
      type = types.ints.between 1 65535;
      default = 8000;
      description = "The receiver's private Restic REST port. Set the same value on both hosts.";
    };

    source = {
      enable = mkEnableOption "identity backups from this host to homelab";
      passwordFile = mkOption {
        type = runtimePath;
        description = "Runtime file containing the Restic repository encryption password.";
      };
      environmentFile = mkOption {
        type = runtimePath;
        description = "Runtime file containing RESTIC_REST_USERNAME=identity and RESTIC_REST_PASSWORD.";
      };
      startAt = mkOption {
        type = types.str;
        default = "*-*-* 02:30:00";
        description = "Systemd calendar schedule for the identity backup, including both database dumps.";
      };
      vaultwardenDataDir = mkOption {
        type = runtimePath;
        default =
          let
            configured = vaultwarden.config.DATA_FOLDER or (vaultwarden.config.dataFolder or null);
          in
          if configured != null then
            configured
          else if lib.versionOlder config.system.stateVersion "24.11" then
            "/var/lib/bitwarden_rs"
          else
            "/var/lib/vaultwarden";
        defaultText = lib.literalMD "Vaultwarden's NixOS `DATA_FOLDER`";
        description = "Vaultwarden's actual DATA_FOLDER, with its RSA keys, attachments and sends.";
      };
    };

    receiver = {
      enable = mkEnableOption "the private, append-only identity backup receiver";
      dataDir = mkOption {
        type = runtimePath;
        default = "/var/lib/restic-identity";
        description = "Persistent directory for the REST server. The repository is its identity subdirectory.";
      };
      htpasswdFile = mkOption {
        type = runtimePath;
        description = "Root-readable runtime htpasswd file with a bcrypt entry for identity.";
      };
    };
  };

  config = mkMerge [
    (mkIf (cfg.source.enable || cfg.receiver.enable) {
      assertions = [
        {
          assertion = config.networking.nftables.enable && (useWireGuard || config.services.tailscale.enable);
          message =
            if useWireGuard then
              "Identity recovery over WireGuard requires nftables."
            else
              "Identity recovery requires Tailscale and nftables.";
        }
        {
          assertion =
            builtins.match (if useWireGuard then wireguardAddress else tailnetAddress) cfg.receiverAddress
            != null;
          message =
            if useWireGuard then
              "Identity recovery over WireGuard requires a private RFC 1918 receiverAddress."
            else
              "Identity recovery over the tailnet requires a Headscale receiverAddress in 100.64.0.0/10.";
        }
        {
          assertion = !(cfg.source.enable && cfg.receiver.enable);
          message = "Identity recovery requires separate source and receiver hosts.";
        }
      ];
    })

    (mkIf cfg.source.enable {
      assertions = [
        {
          assertion =
            config.services.postgresql.enable
            && pocketId.enable
            && vaultwarden.enable
            && vaultwarden.dbBackend == "postgresql";
          message = "Identity backups require Pocket ID and Vaultwarden using local PostgreSQL.";
        }
        {
          assertion = pocketId.credentials ? ENCRYPTION_KEY;
          message = "Set services.pocket-id.credentials.ENCRYPTION_KEY for recoverable identity backups.";
        }
        {
          assertion =
            let
              outsideBackup = file: dir: !lib.hasPrefix "${lib.removeSuffix "/" dir}/" file;
            in
            lib.all
              (
                file:
                lib.all (outsideBackup file) [
                  vaultDir
                  (toString pocketId.dataDir)
                  dumpDir
                ]
              )
              [
                cfg.source.passwordFile
                cfg.source.environmentFile
              ];
          message = "Keep Restic's password and REST credentials outside the backed-up directories.";
        }
      ];

      services.postgresqlBackup = {
        enable = true;
        inherit databases;
        startAt = [ ];
        location = "/var/backup/identity-postgresql";
        compression = "none";
        pgdumpOptions = "--no-owner --no-privileges";
      };

      services.restic.backups.identity = {
        repository = "rest:http://${address}/identity/";
        inherit (cfg.source) passwordFile environmentFile;
        paths = dumps ++ [
          vaultDir
          (toString pocketId.dataDir)
          keyPath
        ];
        exclude = [ "${vaultDir}/icon_cache" ];
        extraBackupArgs = [ "--tag identity" ];
        timerConfig = {
          OnCalendar = cfg.source.startAt;
          Persistent = true;
        };
        createWrapper = false;
      };

      systemd.services.restic-backups-identity = {
        requires = dumpUnits ++ [ "nftables.service" ];
        after = dumpUnits ++ [
          "nftables.service"
          networkUnit
        ];
        wants = [ networkUnit ];
        serviceConfig = {
          LoadCredential = lib.optional (
            pocketId.credentials ? ENCRYPTION_KEY
          ) "pocket-id-encryption-key:${toString pocketId.credentials.ENCRYPTION_KEY}";
          ExecStartPre = map (path: "${pkgs.coreutils}/bin/test -s \"${path}\"") (
            dumps
            ++ [
              "${vaultDir}/rsa_key.pem"
              keyPath
            ]
          );
        };
      };

      # Do not send REST credentials to an alternate route if the tunnel is down.
      networking.nftables.tables.identity-recovery = {
        family = "ip";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            oifname != "${interface}" ${receiverMatch} drop
          }
        '';
      };
    })

    (mkIf cfg.receiver.enable {
      assertions = [
        {
          assertion = config.networking.firewall.enable;
          message = "Identity recovery requires the receiver firewall.";
        }
      ];

      services.restic.server = {
        enable = true;
        listenAddress = address;
        inherit (cfg.receiver) dataDir;
        extraFlags = [
          "--htpasswd-file"
          "%d/receiver.htpasswd"
        ];
        appendOnly = true;
        privateRepos = true;
      };

      systemd.sockets.restic-rest-server = {
        requires = [ "nftables.service" ];
        after = [ "nftables.service" ];
      };
      systemd.services.restic-rest-server = {
        unitConfig.RequiresMountsFor = cfg.receiver.dataDir;
        serviceConfig.LoadCredential = "receiver.htpasswd:${cfg.receiver.htpasswdFile}";
      };
      environment.systemPackages = [ pkgs.restic ];

      networking.firewall.interfaces.${interface}.allowedTCPPorts = [ cfg.port ];
      networking.nftables.tables.identity-recovery = {
        family = "ip";
        content = ''
          chain input {
            type filter hook input priority filter; policy accept;
            iifname != "${interface}" ${receiverMatch} drop
          }
        '';
      };
    })
  ];
}
