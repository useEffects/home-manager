{ config, ... }:

let
  inherit (import ../../users/may) username;
  inherit (config.sops) placeholder secrets templates;
in
{
  # The file also keeps the logins of the other apps, so that there is one place
  # to look them up. The server decrypts it with its SSH host key.
  sops = {
    defaultSopsFile = ./secrets.yaml;
    secrets = {
      "hashes/server".neededForUsers = true;
      "hashes/vaultwarden-admin" = { };
      "logins/pihole" = { };
    };
    templates = {
      "pihole.env" = {
        content = "FTLCONF_webserver_api_password='${placeholder."logins/pihole"}'";
        restartUnits = [ "pihole-ftl.service" ];
      };
      "vaultwarden.env" = {
        content = "ADMIN_TOKEN='${placeholder."hashes/vaultwarden-admin"}'";
        restartUnits = [ "vaultwarden.service" ];
      };
    };
  };

  users = {
    mutableUsers = false;
    users.${username}.hashedPasswordFile = secrets."hashes/server".path;
  };
  services.vaultwarden.environmentFile = templates."vaultwarden.env".path;
  systemd.services.pihole-ftl.serviceConfig.EnvironmentFile = templates."pihole.env".path;
}
