{ config, lib, ... }:

let
  inherit (lib) mkOption types;
  inherit (config.homelab.juniper) appHosts;
  cfg = config.homelab.juniper.status;
  inherit (import ./address.nix) mayzeeAddress mayzeePort;
  juniper = "Juniper — VPS";
  mayzee = "Mayzee — Homelab";
  aprilia = "Aprilia — Gitea Actions / ML";
  actionsPath = "/api/v1/repos/${cfg.actionsRepository}/actions";
  dependencies = [
    "postgresql.target"
    "nftables.service"
  ];

  check = group: name: url: {
    inherit group name url;
    interval = "1m";
    conditions = [ "[STATUS] == 200" ];
    client.ignore-redirect = true;
    ui = {
      hide-url = true;
      hide-hostname = true;
      hide-port = true;
      hide-errors = true;
      hide-conditions = true;
    };
  };
  local =
    name: port: path:
    check juniper name "http://127.0.0.1:${toString port}${path}";
  private =
    group: name: app: path:
    check group name "http://${mayzeeAddress}:${toString mayzeePort}${path}"
    // {
      headers = {
        Host = appHosts.${app};
        "X-Forwarded-Proto" = "https";
      };
    };
  api =
    name: path: conditions: showState:
    let
      base = private aprilia name "gitea" path;
    in
    base
    // {
      headers = base.headers // {
        Authorization = "token \${GATUS_GITEA_TOKEN}";
      };
      conditions = base.conditions ++ conditions;
      ui = base.ui // {
        hide-conditions = false;
        dont-resolve-failed-conditions = true;
        resolve-successful-conditions = showState;
      };
    };
  workflow =
    name: file:
    api "${name} (last completed run)"
      "${actionsPath}/workflows/${file}/runs?branch=main&status=completed&limit=1"
      [
        "len([BODY].workflow_runs) == any(0, 1)"
        # Gitea's completed filter includes these three unsuccessful conclusions.
        "[BODY].workflow_runs[0].conclusion != any(failure, cancelled, skipped)"
      ]
      false;
in
{
  options.homelab.juniper.status = {
    actionsRepository = mkOption {
      type = types.nullOr (types.strMatching "[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+");
      default = null;
      example = "homelab/home-manager";
      description = "Gitea owner/repository for the NixOS build and Immich ML workflow checks on main.";
    };

    runnerIds = mkOption {
      type = types.attrsOf types.ints.positive;
      default = { };
      example = {
        aprilia-nix = 1;
      };
      description = "Gitea repository runner IDs keyed by their registered names. Parked or disabled runners are not outages.";
    };
  };

  config = {
    assertions = [
      {
        assertion = cfg.runnerIds == { } || cfg.actionsRepository != null;
        message = "Set Juniper's Gitea Actions repository when monitoring repository runners.";
      }
    ];

    services.gatus = {
      enable = true;
      environmentFile = lib.mkIf (cfg.actionsRepository != null) "/var/lib/homelab-secrets/gatus.env";
      settings = {
        web.address = "127.0.0.1";
        storage = {
          type = "postgres";
          path = "host=/run/postgresql user=gatus dbname=gatus sslmode=disable";
        };
        ui =
          (import ../../appearance/gatus-theme.nix {
            inherit lib;
            inherit (config) catppuccin;
          })
          // {
            title = "Homelab status";
            header = "Homelab status";
            default-sort-by = "group";
            dashboard-subheading = "Aprilia runs on demand. A parked worker or a queued job is not an outage.";
          };
        endpoints = [
          (local "Gatus" config.services.gatus.settings.web.port "/health")
          (local "Pocket ID" config.services.pocket-id.settings.PORT "/.well-known/openid-configuration")
          (local "Vaultwarden" config.services.vaultwarden.config.ROCKET_PORT "/alive")
          (private mayzee "Immich" "immich" "/api/server/ping")
          (private mayzee "Gitea" "gitea" "/api/healthz")
          (private mayzee "Jellyfin" "jellyfin" "/health")
          (private mayzee "Navidrome" "navidrome" "/ping")
          (private mayzee "Camera publisher" "publish" "/")
          (private mayzee "Camera viewer" "watch" "/player.css")
          (private aprilia "Gitea API" "gitea" "/api/v1/version")
        ]
        ++ lib.optionals (cfg.actionsRepository != null) (
          [
            (workflow "NixOS build" "nixos-build.yml")
            (workflow "Immich ML" "immich-ml.yml")
          ]
          ++ lib.mapAttrsToList (
            name: id:
            api "${name} (on demand)" "${actionsPath}/runners/${toString id}" [
              "[BODY].name == ${name}"
              "[BODY].status == any(online, offline)"
              "[BODY].disabled == any(true, false)"
            ] true
          ) cfg.runnerIds
        );
      };
    };

    services.postgresql = {
      ensureDatabases = [ "gatus" ];
      ensureUsers = [
        {
          name = "gatus";
          ensureDBOwnership = true;
        }
      ];
    };

    systemd.services.gatus = {
      after = dependencies;
      requires = dependencies;
      environment.NO_PROXY = "127.0.0.1,${mayzeeAddress}";
    };
  };
}
