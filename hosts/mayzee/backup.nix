{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.mayzee;
  backup = cfg.backup;
  immich = config.services.immich;
  gitea = config.services.gitea;
  inherit (import ./types.nix { inherit lib; }) runtimePath;
  databases = [
    immich.database.name
    gitea.database.name
  ];
  dumpUnits = map (name: "postgresqlBackup-${name}.service") databases;
  dumps = map (name: "${toString config.services.postgresqlBackup.location}/${name}.sql") databases;
  dataPaths = lib.unique (
    [
      (toString immich.mediaLocation)
      gitea.stateDir
      gitea.repositoryRoot
      cfg.mediaRoot
    ]
    ++ dumps
  );
  within = parent: path: parent == path || lib.hasPrefix "${lib.removeSuffix "/" parent}/" path;
in
{
  imports = [ ../../nixos/homelab-recovery ];

  options.services.mayzee.backup = {
    enable = lib.mkEnableOption "Mayzee's local encrypted Immich, Gitea and media backups";
    repository = lib.mkOption {
      type = runtimePath;
      default = "/var/backup/mayzee-restic";
      description = "Dedicated local Restic repository; use a separate mounted disk for production.";
    };
    passwordFile = lib.mkOption {
      type = runtimePath;
      default = "${cfg.secretsDirectory}/restic-mayzee-password";
      description = "Root-readable local Restic repository password.";
    };
    startAt = lib.mkOption {
      type = lib.types.str;
      default = "*-*-* 03:30:00";
      description = "Systemd calendar for the local backup following fresh DB dumps.";
    };
    receiver = {
      enable = lib.mkEnableOption "the append-only Juniper identity backup receiver on wg-app";
      htpasswdFile = lib.mkOption {
        type = runtimePath;
        default = "${cfg.secretsDirectory}/restic-identity-htpasswd";
        description = "Root-readable bcrypt htpasswd with the Juniper sender's identity account.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf backup.receiver.enable {
      services.identityRecovery = {
        transport = "wireguard";
        wireguardInterface = cfg.appInterface;
        receiverAddress = cfg.appAddress;
        receiver = {
          enable = true;
          inherit (backup.receiver) htpasswdFile;
        };
      };
    })
    (lib.mkIf backup.enable {
      assertions = [
        {
          assertion =
            cfg.enable
            && immich.database.enable
            && gitea.database.type == "postgres"
            && gitea.database.createDatabase;
          message = "Mayzee local backups require the Immich and Gitea services with local PostgreSQL.";
        }
        {
          assertion = lib.all (
            path:
            !(within path backup.repository)
            && !(within backup.repository path)
            && !(within path backup.passwordFile)
          ) dataPaths;
          message = "Keep Mayzee's Restic repository and password outside the backed-up paths.";
        }
      ];

      services.postgresqlBackup = {
        enable = true;
        inherit databases;
        startAt = [ ];
        location = "/var/backup/mayzee-postgresql";
        compression = "none";
        pgdumpOptions = "--no-owner --no-privileges";
      };

      services.restic.backups.mayzee = {
        inherit (backup) repository passwordFile;
        initialize = true;
        createWrapper = false;
        paths = dataPaths;
        exclude = [
          "${immich.mediaLocation}/backups"
          "${immich.mediaLocation}/thumbs"
          "${immich.mediaLocation}/encoded-video"
          "${gitea.stateDir}/log"
          "${gitea.stateDir}/tmp"
        ];
        extraBackupArgs = [ "--tag mayzee" ];
        timerConfig = {
          OnCalendar = backup.startAt;
          Persistent = true;
        };
      };

      systemd.services.restic-backups-mayzee = {
        requires = dumpUnits;
        after = dumpUnits;
        unitConfig.RequiresMountsFor = dataPaths ++ [ backup.repository ];
        serviceConfig.ExecStartPre = map (path: "${lib.getExe' pkgs.coreutils "test"} -s ${path}") dumps;
      };

      systemd.tmpfiles.settings."10-mayzee-backup".${backup.repository}.d = {
        user = "root";
        group = "root";
        mode = "0700";
      };
    })
  ];
}
