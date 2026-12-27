{
  # Nothing listens on the public address except Tailscale, so whoever tries to
  # connect to it is scanning. The first attempt bans the address.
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
    jails.portscan = {
      filter.Definition = {
        failregex = ''kernel: \[[ \d.]+\] refused connection: IN=eth0 .*SRC=<HOST> '';
        journalmatch = "_TRANSPORT=kernel";
      };
      settings = {
        maxretry = 1;
        # Only new connections are dropped. A scan with a forged source address
        # can't cut the server off from, say, its DNS upstreams.
        action = ''nftables[name=portscan, type=custom, rule_match-custom="ct state new", blocktype=drop]'';
      };
    };
  };
}
