{ config, ... }:

let
  inherit (import ./address.nix) domain ipv4 publicIpv4;
  cfg = config.services.homelabRewind;
  publisherSecret = "logins/rewind-publisher";
  viewerPort = 8445;
  publisherPort = 8446;
  site = port: handle: {
    listen = [ ":${toString port}" ];
    protocols = [
      "h1"
      "h2"
    ];
    automatic_https.disable_redirects = true;
    routes = [
      {
        match = [ { host = [ domain ]; } ];
        inherit handle;
        terminal = true;
      }
      {
        handle = [
          {
            handler = "static_response";
            status_code = 404;
          }
        ];
      }
    ];
  };
in
{
  imports = [ ../../nixos/rewind ];

  sops.secrets.${publisherSecret} = { };
  sops.templates."rewind-ingest.env" = {
    content = "MTX_AUTHINTERNALUSERS_0_PASS=${config.sops.placeholder.${publisherSecret}}";
    restartUnits = [ "rewind-ingest.service" ];
  };

  services.homelabRewind = {
    enable = true;
    watchOrigin = "https://${domain}:${toString viewerPort}";
    publishOrigin = "https://${domain}:${toString publisherPort}";
    iceHosts = [
      publicIpv4
      ipv4
    ];
    publisherEnvironmentFile = config.sops.templates."rewind-ingest.env".path;
  };

  networking.firewall = {
    allowedTCPPorts = [
      viewerPort
      publisherPort
    ];
    allowedUDPPorts = [ 8189 ];
  };

  services.caddy.settings.apps.http.servers = {
    rewind = site viewerPort cfg.handlers.watch;
    rewind-publish = site publisherPort cfg.handlers.publish;
  };
}
