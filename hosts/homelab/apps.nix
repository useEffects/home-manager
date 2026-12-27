{ lib, ... }:

let
  inherit (import ./address.nix) domain;
  inherit (import ../../users/may) username;
  media = "/srv/media";
in
{
  services = {
    immich = {
      enable = true;
      host = "127.0.0.1";
    };

    gitea = {
      enable = true;
      database.type = "postgres";
      settings = {
        server = {
          HTTP_ADDR = "127.0.0.1";
          ROOT_URL = "https://${domain}:3000/";
          SSH_DOMAIN = domain;
        };
        service.DISABLE_REGISTRATION = true;
        session.COOKIE_SECURE = true;
      };
    };

    jellyfin.enable = true;

    navidrome = {
      enable = true;
      settings.MusicFolder = "${media}/music";
    };

    uptime-kuma.enable = true;

    vaultwarden = {
      enable = true;
      dbBackend = "postgresql";
      configurePostgres = true;
      domain = "${domain}:8222";
      config = {
        ROCKET_ADDRESS = "127.0.0.1";
        ROCKET_PORT = 8222;
        SIGNUPS_ALLOWED = false;
      };
    };
  };

  systemd.tmpfiles.settings."10-media" =
    lib.genAttrs
      [
        media
        "${media}/movies"
        "${media}/shows"
        "${media}/music"
      ]
      (_: {
        d = {
          user = username;
          group = "users";
          mode = "0755";
        };
      });
}
