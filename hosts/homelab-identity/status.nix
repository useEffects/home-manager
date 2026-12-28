{ config, lib, ... }:

let
  check = name: port: path: {
    inherit name;
    url = "http://127.0.0.1:${toString port}${path}";
    interval = "1m";
    conditions = [ "[STATUS] == 200" ];
    ui = {
      hide-url = true;
      hide-hostname = true;
      hide-port = true;
    };
  };
in
{
  config = lib.mkIf (config.homelab.identity.statusHost != null) {
    services.gatus = {
      enable = true;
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
          };
        endpoints = [
          (check "Gatus" config.services.gatus.settings.web.port "/health")
          (check "Pocket ID" config.services.pocket-id.settings.PORT "/.well-known/openid-configuration")
          (check "Vaultwarden" config.services.vaultwarden.config.ROCKET_PORT "/alive")
        ];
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
      after = [ "postgresql.target" ];
      requires = [ "postgresql.target" ];
    };
  };
}
