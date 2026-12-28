{ lib, ... }:

let
  inherit (lib) mkEnableOption mkOption types;
  dnsName = types.strMatching "[a-z0-9]([a-z0-9-]*[a-z0-9])?([.][a-z0-9]([a-z0-9-]*[a-z0-9])?)+";
in
{
  imports = [
    ./apps.nix
    ./recovery.nix
    ./status.nix
  ];

  options.homelab.juniper = {
    appHosts =
      lib.genAttrs
        [
          "pocket-id"
          "vaultwarden"
          "status"
          "immich"
          "gitea"
          "jellyfin"
          "navidrome"
          "publish"
          "watch"
        ]
        (
          app:
          mkOption {
            type = dnsName;
            default = "${app}.homelab.test";
            description = "Juniper's HTTPS hostname for ${app}. Use the same name on Mayzee for proxied apps.";
          }
        );

    publicHttps = mkEnableOption "public application HTTPS with ACME certificates";

    adminClientAddresses = mkOption {
      type = types.listOf (
        types.strMatching "172\\.29\\.43\\.([2-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-4])"
      );
      default = [ ];
      example = [ "172.29.43.2" ];
      description = "Exact wg-edge-admin peer IPv4 addresses allowed private app access and onboarding.";
    };
  };
}
