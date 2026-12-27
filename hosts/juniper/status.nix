{ config, lib, ... }:

let
  inherit (lib) mkOption types;
  inherit (config.homelab.juniper) appHosts;
  cfg = config.homelab.juniper.status;
  inherit (import ./address.nix) mayzeeAddress mayzeePort;
  juniper = "Juniper — VPS";
  mayzee = "Mayzee — Homelab";
  aprilia = "Aprilia — Gitea Actions / ML";
  needsToken = cfg.actionsRepository != null || cfg.workerChecks != { };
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
      "/api/v1/repos/${cfg.actionsRepository}/actions/workflows/${file}/runs?branch=main&status=completed&limit=1"
      [
        "has([BODY].workflow_runs) == true"
        "[BODY].workflow_runs[0].conclusion != failure"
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

    workerChecks = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            path = mkOption {
              type = types.strMatching "/[^[:space:]#]+";
              description = "Read-only JSON status path on the Gitea origin via Mayzee.";
            };
            stateField = mkOption {
              type = types.strMatching "[a-zA-Z0-9_]+([.][a-zA-Z0-9_]+)*";
              default = "status";
              description = "JSON field for the worker's online, offline or paused state.";
            };
          };
        }
      );
      default = { };
      description = "Optional worker status checks. Offline and paused are healthy for on-demand Aprilia workers.";
    };
  };

  config = {
    services.gatus = {
      enable = true;
      environmentFile = lib.mkIf needsToken "/var/lib/homelab-secrets/gatus.env";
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
        ++ lib.optionals (cfg.actionsRepository != null) [
          (workflow "NixOS build" "nixos-build.yml")
          (workflow "Immich ML" "immich-ml.yml")
        ]
        ++ lib.mapAttrsToList (
          name: worker:
          api "${name} (on demand)" worker.path [
            "[BODY].${worker.stateField} == any(online, offline, paused)"
          ] true
        ) cfg.workerChecks;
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
