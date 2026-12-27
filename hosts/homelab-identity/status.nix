{ config, lib, ... }:

let
  inherit (config.catppuccin) accent flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  darkFlavor = if flavor == "latte" then "mocha" else flavor;

  theme =
    variant:
    let
      color =
        role:
        let
          inherit (palette.${variant}.colors.${role}.hsl) h s l;
        in
        "${toString h} ${toString (s * 100)}% ${toString (l * 100)}%";
    in
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (property: role: "    --${property}: ${color role};") {
        background = "crust";
        foreground = "text";
        card = "base";
        card-foreground = "text";
        popover = "mantle";
        popover-foreground = "text";
        primary = accent;
        primary-foreground = "base";
        secondary = "surface0";
        secondary-foreground = "text";
        muted = "mantle";
        muted-foreground = "subtext0";
        accent = "surface0";
        accent-foreground = "text";
        destructive = "red";
        destructive-foreground = "base";
        border = "surface0";
        input = "surface1";
        ring = accent;
      }
    );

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
        ui = {
          title = "Homelab status";
          header = "Homelab status";
          dark-mode = flavor != "latte";
          # Gatus loads its built-in stylesheet after custom.css.
          custom-css = ''
            html:root {
            ${theme "latte"}
            }
            html:root.dark {
            ${theme darkFlavor}
            }
          '';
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
