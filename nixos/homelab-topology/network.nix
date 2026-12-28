{ role }:
{
  config,
  lib,
  ...
}:
let
  cfg = config.homelab.topology;
  inherit (import ./layout.nix) azure services wireguard;
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    types
    ;
  edge = role == "juniper";
  home = role == "mayzee";
  desktop = role == "aprilia";
  appIf = "wg-app";
  adminIf = if edge then "wg-edge-admin" else "wg-admin";
  port = toString;
  runtimeDir = "/var/lib/homelab-secrets";
  adminSource = if edge then wireguard.edgeClient else wireguard.homeClient;

  tunnels = import ./tunnels.nix {
    inherit role;
    inherit (cfg)
      azureLab
      edgeEndpoint
      mayzeeLanAddress
      publicKeys
      ;
  };
  tunnel =
    name: link:
    if cfg.bootstrap then
      { configFile = "${runtimeDir}/bootstrap/${name}.conf"; }
    else
      link // { privateKeyFile = "${runtimeDir}/${name}.key"; };

  publicKey = types.strMatching "[A-Za-z0-9+/]{43}=";
  requiredKeys =
    (
      if edge then
        [ "mayzeeApp" ] ++ lib.optional cfg.azureLab "apriliaApp"
      else if home then
        [
          "juniperApp"
          "apriliaAdmin"
        ]
      else
        [ "mayzeeAdmin" ] ++ lib.optional cfg.azureLab "juniperApp"
    )
    ++ lib.optional (edge || home) "operator";

  # The Azure link carries only authenticated WG packets. Internet traffic for
  # the private VNet is NATed on Juniper, not routed to an Azure private address.
  privateDestinations = "{ 0.0.0.0/8, 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 168.63.129.16, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16, 224.0.0.0/4, 240.0.0.0/4 }";
  edgeForward = ''
    iifname "${cfg.uplink}" oifname "${appIf}" ip daddr ${wireguard.homeApp} udp dport { ${port wireguard.homeAdminPort}, ${port services.cameraMedia} } ct status dnat accept
  ''
  + lib.optionalString cfg.azureLab ''
    iifname "${appIf}" oifname "${cfg.uplink}" ip saddr { ${wireguard.homeApp}, ${wireguard.desktopEgress} } ip daddr != ${privateDestinations} accept
  '';
  homeForward = ''
    iifname "${adminIf}" oifname "${cfg.uplink}" ip saddr ${wireguard.homeClient} ip daddr ${cfg.homeLan} accept
    iifname "${adminIf}" oifname "${adminIf}" ip saddr ${wireguard.homeClient} ip daddr ${wireguard.desktopAdmin} tcp dport 22 accept
  '';
  edgeNat = ''
    chain prerouting {
      type nat hook prerouting priority dstnat; policy accept;
      iifname "${cfg.uplink}" fib daddr type local udp dport { ${port wireguard.homeAdminPort}, ${port services.cameraMedia} } dnat to ${wireguard.homeApp}
    }
    chain postrouting {
      type nat hook postrouting priority srcnat; policy accept;
      oifname "${appIf}" ip daddr ${wireguard.homeApp} udp dport { ${port wireguard.homeAdminPort}, ${port services.cameraMedia} } ct status dnat snat to ${wireguard.edgeApp}
      ${lib.optionalString cfg.azureLab ''
        iifname "${appIf}" oifname "${cfg.uplink}" ip saddr { ${wireguard.homeApp}, ${wireguard.desktopEgress} } ip daddr != ${privateDestinations} masquerade
      ''}
    }
  '';
  homeNat = ''
    chain postrouting {
      type nat hook postrouting priority srcnat; policy accept;
      iifname "${adminIf}" oifname "${cfg.uplink}" ip saddr ${wireguard.homeClient} ip daddr ${cfg.homeLan} masquerade
    }
  '';
in
{
  options.homelab.topology = {
    enable = mkEnableOption "the three-host WireGuard topology";
    azureLab = mkEnableOption "tunnelled egress for the isolated Azure home VNet";
    bootstrap = mkEnableOption "root-only WireGuard seed configs instead of deployed peer options";
    uplink = mkOption {
      type = types.strMatching "[A-Za-z0-9_.-]{1,15}";
      default = "eth0";
      description = "Juniper WAN or Mayzee/Aprilia LAN interface name.";
    };
    edgeEndpoint = mkOption {
      type = types.strMatching "[a-zA-Z0-9.-]+";
      default = "juniper.homelab.test";
      description = "Juniper IPv4 address or DNS name outside the Azure rehearsal.";
    };
    homeLan = mkOption {
      type = types.strMatching "[0-9.]+/[0-9]+";
      default = azure.homeCidr;
      description = "IPv4 LAN prefix accessible to the enrolled home admin peer.";
    };
    mayzeeLanAddress = mkOption {
      type = types.strMatching "[0-9.]+";
      default = azure.mayzee;
      description = "Mayzee's LAN address, used for Aprilia's admin tunnel.";
    };
    apriliaLanAddress = mkOption {
      type = types.strMatching "[0-9.]+";
      default = azure.aprilia;
      description = "Aprilia's LAN address, allowed to initiate its admin tunnel.";
    };
    publicKeys = mkOption {
      type = types.attrsOf publicKey;
      default = { };
      description = ''
        Public WireGuard keys. Set juniperApp, mayzeeApp, mayzeeAdmin, apriliaAdmin,
        and operator for the applicable peers, plus apriliaApp for Azure egress.
        Each interface's own private key is a runtime credential, not a Nix input.
      '';
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      assertions = [
        {
          assertion = edge || home || desktop;
          message = "WireGuard topology role must be juniper, mayzee, or aprilia.";
        }
        {
          assertion = cfg.bootstrap || lib.all (name: cfg.publicKeys ? ${name}) requiredKeys;
          message = "Set the missing homelab.topology.publicKeys entries for ${role}: ${
            lib.concatStringsSep ", " (lib.filter (name: !(builtins.hasAttr name cfg.publicKeys)) requiredKeys)
          }.";
        }
      ];
      networking.nftables.enable = true;
      networking.wg-quick.interfaces = lib.mapAttrs tunnel tunnels;
      networking.firewall = {
        enable = true;
        filterForward = true;
        extraInputRules = ''
          iifname "${adminIf}" ip saddr ${adminSource} tcp dport 22 accept
        '';
      };
      systemd.tmpfiles.settings."10-homelab-credentials".${runtimeDir}.d = {
        user = "root";
        group = "root";
        mode = "0700";
      };
    }
    (mkIf edge {
      boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
      networking.firewall.interfaces.${cfg.uplink}.allowedUDPPorts = [
        wireguard.edgeAdminPort
      ]
      ++ lib.optional (!cfg.azureLab) wireguard.appPort;
      networking.firewall.extraInputRules = lib.mkIf cfg.azureLab ''
        iifname "${cfg.uplink}" ip saddr ${azure.linkNat} udp dport ${port wireguard.appPort} accept
        iifname "${cfg.uplink}" ip saddr 168.63.129.16 tcp dport ${port azure.linkProbe} accept
      '';
      networking.firewall.extraForwardRules = edgeForward;
      networking.nftables.tables.homelab-nat = {
        family = "ip";
        content = edgeNat;
      };
    })
    (mkIf home {
      boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
      networking.firewall.extraInputRules = ''
        iifname "${cfg.uplink}" ip saddr ${cfg.apriliaLanAddress} udp dport ${port wireguard.homeAdminPort} accept
        iifname "${appIf}" ip saddr ${wireguard.edgeApp} udp dport { ${port wireguard.homeAdminPort}, ${port services.cameraMedia} } accept
      '';
      networking.firewall.extraForwardRules = homeForward;
      networking.nftables.tables.homelab-nat = {
        family = "ip";
        content = homeNat;
      };
      networking.nftables.tables.homelab-app-guard = {
        family = "inet";
        content = ''
          chain input {
            type filter hook input priority -5; policy accept;
            iifname "${appIf}" ct state established,related accept
            iifname "${appIf}" ip saddr ${wireguard.edgeApp} tcp dport { ${port services.webBackend}, ${port services.recovery} } accept
            iifname "${appIf}" ip saddr ${wireguard.edgeApp} udp dport { ${port services.cameraMedia}, ${port wireguard.homeAdminPort} } accept
            iifname "${appIf}" drop
          }
        '';
      };
    })
    (mkIf desktop {
      networking.nftables.tables.homelab-app-guard = mkIf cfg.azureLab {
        family = "inet";
        content = ''
          chain input {
            type filter hook input priority -5; policy accept;
            iifname "${appIf}" ct state established,related accept
            iifname "${appIf}" drop
          }
        '';
      };
    })
  ]);
}
