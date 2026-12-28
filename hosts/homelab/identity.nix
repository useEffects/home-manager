{ config, ... }:

let
  inherit (import ./address.nix) identityDomain identityPort;
  secret = "identity/encryption-key";
in
{
  sops.secrets.${secret}.restartUnits = [ "pocket-id.service" ];

  services.pocket-id = {
    enable = true;
    credentials.ENCRYPTION_KEY = config.sops.secrets.${secret}.path;
    settings = {
      APP_URL = "https://${identityDomain}:${toString identityPort}";
      HOST = "127.0.0.1";
      PORT = 1411;
      DB_CONNECTION_STRING = "postgresql:///pocket-id?host=/run/postgresql&user=pocket-id&sslmode=disable";
      ANALYTICS_DISABLED = true;
      VERSION_CHECK_DISABLED = true;
    };
  };

  services.postgresql = {
    ensureDatabases = [ "pocket-id" ];
    ensureUsers = [
      {
        name = "pocket-id";
        ensureDBOwnership = true;
      }
    ];
  };

  systemd.services.pocket-id = {
    after = [ "postgresql.target" ];
    requires = [ "postgresql.target" ];
  };

  # The first visitor becomes admin. Only the owner's tailnet can reach setup.
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ identityPort ];
}
