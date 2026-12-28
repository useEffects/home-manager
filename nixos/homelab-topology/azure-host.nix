{ role }:
{
  lib,
  modulesPath,
  pkgs,
  ...
}:
let
  inherit (import ./layout.nix) azure wireguard;
  edge = role == "juniper";
  gateway = if edge then "10.77.0.1" else "10.76.0.1";
in
{
  imports = [ (modulesPath + "/virtualisation/azure-image.nix") ];

  homelab.topology = {
    enable = true;
    azureLab = true;
    bootstrap = true;
  };
  virtualisation.azureImage.vmGeneration = "v2";
  boot.loader.grub.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;
  services.cloud-init = {
    enable = lib.mkForce false;
    network.enable = lib.mkForce false;
  };
  services.waagent.enable = lib.mkForce false;
  zramSwap.enable = true;

  networking = {
    enableIPv6 = false;
    useDHCP = false;
    nameservers = [ "168.63.129.16" ];
    firewall.extraInputRules = lib.mkIf edge ''
      iifname "wg-app" ip saddr { ${wireguard.homeApp}, ${wireguard.desktopEgress} } tcp dport 443 accept
    '';
  };
  systemd.network = {
    enable = true;
    networks."20-azure" = {
      matchConfig.Name = "eth0";
      networkConfig.DHCP = "ipv4";
      routes = [
        {
          Destination = "168.63.129.16/32";
          Gateway = gateway;
        }
      ];
    };
  };

  # The Azure Standard LB uses a TCP health probe for its UDP forwarding rule.
  systemd.sockets.homelab-link-probe = lib.mkIf edge {
    wantedBy = [ "sockets.target" ];
    listenStreams = [ "${azure.juniper}:${toString azure.linkProbe}" ];
    socketConfig = {
      Accept = true;
      FreeBind = true;
    };
  };
  systemd.services."homelab-link-probe@" = lib.mkIf edge {
    serviceConfig = {
      ExecStart = "${lib.getExe' pkgs.coreutils "true"}";
      StandardInput = "socket";
    };
  };
}
