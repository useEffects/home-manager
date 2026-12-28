{ role, settingsPath }:
{ config, lib, ... }:
let
  cfg = config.homelab.azureRehearsal;
  inherit (import ./layout.nix) wireguard;
  homeNames = [
    "immich"
    "gitea"
    "jellyfin"
    "navidrome"
    "publish"
    "watch"
  ];
  appHosts = lib.genAttrs (
    homeNames
    ++ [
      "pocket-id"
      "vaultwarden"
      "status"
    ]
  ) (name: "${name}.${cfg.dnsSuffix}");
  secretFiles = cfg.secretFiles.${role} or [ ];
in
{
  options.homelab.azureRehearsal = {
    dnsSuffix = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9]([a-z0-9.-]*[a-z0-9])";
      default = "homelab.test";
      description = "Isolated DNS suffix for the rehearsal's application names.";
    };
    publicIpv4 = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[0-9.]+");
      default = null;
      description = "Juniper's public IPv4 address from the ARM outputs, also advertised for camera ICE.";
    };
    publicHttps = lib.mkEnableOption "public TLS on the rehearsal names after their DNS is ready";
    actionsMonitoring = lib.mkEnableOption "authenticated Gitea workflow checks after provisioning their read token";
    actionsRunnerIds = lib.mkOption {
      type = lib.types.attrsOf lib.types.ints.positive;
      default = { };
      description = "Repository runner IDs keyed by their registered Gitea names.";
    };
    secretFiles = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf (lib.types.strMatching "[a-z0-9.][a-z0-9.-]*"));
      default = { };
      description = "Credential names to install from each role's SOPS-encrypted YAML in the settings input.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (secretFiles != [ ]) {
      sops = {
        defaultSopsFile = settingsPath + "/${role}.yaml";
        age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
        secrets = lib.genAttrs secretFiles (name: {
          path = "/var/lib/homelab-secrets/${name}";
          mode = "0400";
        });
      };
    })
    (lib.optionalAttrs (role == "juniper") {
      homelab.juniper = {
        inherit appHosts;
        inherit (cfg) publicHttps;
        adminClientAddresses = [ wireguard.edgeClient ];
        status.actionsRepository = lib.mkIf cfg.actionsMonitoring "homelab/home-manager";
        status.runnerIds = cfg.actionsRunnerIds;
      };
    })
    (lib.optionalAttrs (role != "juniper") {
      # Private peers reach the same HTTPS origins without hairpinning the Azure
      # public IP. Their connections still use the encrypted backhaul.
      networking.hosts.${wireguard.edgeApp} = builtins.attrValues appHosts;
    })
    (lib.optionalAttrs (role == "mayzee") {
      services.mayzee = {
        enable = true;
        hostnames = lib.getAttrs homeNames appHosts;
        rewind.iceHosts = lib.optional (cfg.publicIpv4 != null) cfg.publicIpv4;
        backup.enable = true;
        backup.receiver.enable = true;
      };
    })
    (lib.optionalAttrs (role == "aprilia") {
      services.aprilia = {
        enable = true;
        giteaUrl = "https://${appHosts.gitea}";
      };
    })
  ];
}
