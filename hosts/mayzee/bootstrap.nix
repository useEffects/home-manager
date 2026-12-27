{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.mayzee;
  gitea = config.services.gitea;
  inherit (import ./types.nix { inherit lib; }) runtimePath;
  inherit (lib) mkOption types;
  email = types.strMatching "[^@[:space:]]+@[^@[:space:]]+";
  giteaName = types.strMatching "[a-z0-9]([a-z0-9._-]{0,62}[a-z0-9])?";
  script = pkgs.writeText "mayzee-bootstrap.py" (builtins.readFile ./bootstrap.py);
  command = "${lib.getExe pkgs.python3} ${script}";
  privateService = {
    Type = "oneshot";
    PrivateTmp = true;
    NoNewPrivileges = true;
    ProtectSystem = "strict";
    ProtectHome = true;
    RestrictAddressFamilies = [
      "AF_UNIX"
      "AF_INET"
      "AF_INET6"
    ];
    IPAddressDeny = "any";
    IPAddressAllow = "localhost";
    UMask = "0077";
    TimeoutStartSec = "2min";
  };
in
{
  options.services.mayzee = {
    immichAdmin = {
      email = mkOption {
        type = email;
        default = "admin@homelab.test";
        description = "Initial Immich admin email (does not change an existing installation).";
      };
      passwordFile = mkOption {
        type = runtimePath;
        default = "${cfg.secretsDirectory}/immich-admin-password";
        description = "Root-readable initial Immich admin password.";
      };
    };
    gitea = {
      owner = mkOption {
        type = giteaName;
        default = "homelab";
        description = "Trusted Gitea admin account and owner of the Actions repository.";
      };
      repository = mkOption {
        type = giteaName;
        default = "home-manager";
        description = "Private trusted repository for the repo-scoped Aprilia runners.";
      };
      adminEmail = mkOption {
        type = email;
        default = "admin@homelab.test";
        description = "Initial Gitea administrator email.";
      };
      passwordFile = mkOption {
        type = runtimePath;
        default = "${cfg.secretsDirectory}/gitea-admin-password";
        description = "Root-readable password of the owner of the trusted Actions repository.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services = {
      mayzee-immich-bootstrap = {
        description = "Initialize the local Immich administrator";
        wantedBy = [ "multi-user.target" ];
        partOf = [ "immich-server.service" ];
        requires = [ "immich-server.service" ];
        after = [ "immich-server.service" ];
        environment = {
          APP_URL = "http://127.0.0.1:${toString config.services.immich.port}";
          ADMIN_EMAIL = cfg.immichAdmin.email;
        };
        serviceConfig = privateService // {
          DynamicUser = true;
          LoadCredential = "password:${cfg.immichAdmin.passwordFile}";
          ExecStart = "${command} immich";
          RemainAfterExit = true;
        };
      };

      mayzee-gitea-bootstrap = {
        description = "Initialize the private Gitea Actions repository";
        wantedBy = [ "multi-user.target" ];
        partOf = [ "gitea.service" ];
        requires = [ "gitea.service" ];
        after = [ "gitea.service" ];
        environment = {
          APP_URL = "http://127.0.0.1:${toString gitea.settings.server.HTTP_PORT}";
          ADMIN_EMAIL = cfg.gitea.adminEmail;
          GITEA_OWNER = cfg.gitea.owner;
          GITEA_REPOSITORY = cfg.gitea.repository;
          GITEA_COMMAND = lib.getExe gitea.package;
          GITEA_WORK_DIR = gitea.stateDir;
          GITEA_CUSTOM = gitea.customDir;
        };
        serviceConfig = privateService // {
          User = gitea.user;
          Group = gitea.group;
          WorkingDirectory = gitea.stateDir;
          StateDirectory = "mayzee-gitea-bootstrap";
          StateDirectoryMode = "0700";
          LoadCredential = "password:${cfg.gitea.passwordFile}";
          ExecStart = "${command} gitea";
          RemainAfterExit = true;
        };
      };
    };
  };
}
