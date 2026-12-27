{ pkgs, ... }:

{
  # This repository is public, so passwords are generated on the server.
  systemd.services.generate-passwords = {
    description = "Generate the Pi-hole and Vaultwarden admin passwords once";
    before = [
      "pihole-ftl.service"
      "vaultwarden.service"
    ];
    requiredBy = [
      "pihole-ftl.service"
      "vaultwarden.service"
    ];
    path = [
      pkgs.libargon2
      pkgs.openssl
    ];
    script = ''
      cd /var/lib/secrets
      if [ ! -e pihole.env ]; then
        password=$(openssl rand -hex 16)
        echo "$password" > pihole
        echo "FTLCONF_webserver_api_password='$password'" > pihole.env
      fi
      if [ ! -e vaultwarden.env ]; then
        password=$(openssl rand -hex 16)
        echo "$password" > vaultwarden-admin
        hash=$(printf %s "$password" | argon2 "$(openssl rand -hex 16)" -id -t 3 -k 65540 -p 4 -l 32 -e)
        echo "ADMIN_TOKEN='$hash'" > vaultwarden.env
      fi
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "secrets";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
  };
}
