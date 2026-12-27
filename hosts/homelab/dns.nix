{
  services.pihole-ftl = {
    enable = true;
    settings.dns = {
      interface = "tailscale0";
      listeningMode = "SINGLE";
      upstreams = [
        "1.1.1.1"
        "9.9.9.9"
      ];
    };
    lists = [
      {
        url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
        description = "StevenBlack: ads, trackers and malware";
      }
    ];
    queryLogDeleter.enable = true;
  };
  services.pihole-web = {
    enable = true;
    ports = [ "127.0.0.1:8081" ];
  };
  systemd.services = {
    pihole-ftl.serviceConfig.EnvironmentFile = "/var/lib/secrets/pihole.env";
    # Downloads the block lists again.
    pihole-ftl-setup.startAt = "weekly";
  };
  networking.firewall.interfaces.tailscale0 = {
    allowedTCPPorts = [ 53 ];
    allowedUDPPorts = [ 53 ];
  };

  # Port 53 belongs to Pi-hole; the server itself asks Azure's resolver.
  services.resolved.enable = false;
  networking.nameservers = [ "168.63.129.16" ];
}
