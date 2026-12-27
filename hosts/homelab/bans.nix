{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ./address.nix) loginServer;
in
{
  networking.firewall.logRefusedConnections = true;
  services.fail2ban = {
    enable = true;
    bantime = "1d";
    bantime-increment = {
      enable = true;
      maxtime = "30d";
    };
    ignoreIP = [
      "100.64.0.0/10"
      "fd7a:115c:a1e0::/48"
      "168.63.129.16"
    ];
    # Remember earlier bans long enough to extend them for repeat offenders.
    daemonSettings.Definition.dbpurgeage = "30d";

    jails =
      lib.mapAttrs
        (
          name:
          {
            journalmatch,
            failregex,
            maxretry,
          }:
          {
            filter.Definition = { inherit journalmatch failregex; };
            settings = {
              inherit maxretry;
              # Only new TCP connections are dropped. The tunnel, which never
              # answers strangers, stays open, and a scan with a forged source
              # address can't cut the server off from, say, its DNS upstreams.
              action = ''nftables[name=${name}, type=custom, rule_match-custom="meta l4proto tcp ct state new", blocktype=drop]'';
            };
          }
        )
        {
          # Knocks on a port where nothing listens.
          portscan = {
            maxretry = 1;
            journalmatch = "_TRANSPORT=kernel";
            failregex = ''kernel: \[[ \d.]+\] refused connection: IN=eth0 .*SRC=<HOST> '';
          };

          # Reaches the login server by its address or a wrong name, or doesn't
          # speak HTTPS. The right name also fails until there is a certificate.
          handshake = {
            maxretry = 1;
            journalmatch = "_SYSTEMD_UNIT=caddy.service";
            failregex = ''"msg":"http: TLS handshake error from <ADDR>:\d+: (?:no certificate available for '(?!${lib.escapeRegex loginServer}')|client sent an HTTP request|tls: first record does not look like)'';
          };

          # Tries out paths on the login server. One mistyped address is fine.
          probe = {
            maxretry = 3;
            journalmatch = "_SYSTEMD_UNIT=caddy.service";
            failregex = ''"msg":"handled request","request":\{"remote_ip":"<ADDR>".*"status":4\d\d'';
          };
        }
      // {
        # Spares the addresses that the tailnet's own devices connect from.
        DEFAULT.settings.ignorecommand = lib.concatStringsSep " | " [
          "${lib.getExe config.services.tailscale.package} debug netmap"
          ''${lib.getExe pkgs.jq} 'any(.Peers[]?.Endpoints[]?; startswith("<ip>:"))' --exit-status''
        ];
      };
  };
}
