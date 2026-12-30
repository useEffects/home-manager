{
  config,
  lib,
  pkgs,
  ...
}:

let
  bootMountPoint =
    if config.boot.loader.systemd-boot.xbootldrMountPoint != null then
      config.boot.loader.systemd-boot.xbootldrMountPoint
    else
      config.boot.loader.efi.efiSysMountPoint;
in
{
  imports = [
    ../../desktop/nixos.nix
    ./cooling.nix
    ./hardware-configuration.nix
    ./lid.nix
    ./wifi.nix
  ];

  boot.loader = {
    systemd-boot = {
      enable = true;
      # The builder publishes Latte for both the new generation and retained rollbacks.
      extraInstallCommands = ''
        for entry in ${lib.escapeShellArg "${bootMountPoint}/loader/entries"}/nixos-*.conf; do
          name="''${entry##*/}"
          [[ -f "$entry" && ! -L "$entry" ]] || continue
          [[ ! -e ${lib.escapeShellArg "${bootMountPoint}/EFI/nixos/.extra-files/loader/entries"}/"$name" ]] || continue
          [[ "$name" =~ ^nixos-([0-9a-f]{64})(\+[0-9]+(-[0-9]+)?)?\.conf$ ]] || continue
          entry_hash="''${BASH_REMATCH[1]}"
          if IFS= read -r title < "$entry" &&
            [[ "$title" == ${lib.escapeShellArg "title ${config.system.nixos.distroName} (latte)"} ]]; then
            checksum=$(${lib.getExe' pkgs.coreutils "sha256sum"} < "$entry")
            if [[ "''${checksum%% *}" == "$entry_hash" ]]; then
              ${lib.getExe' pkgs.coreutils "rm"} -- "$entry"
            fi
          fi
        done
      '';
    };
    efi.canTouchEfiVariables = true;
  };
  # Returning to the base palette with `test` must not prune system history.
  system.activationScripts.pruneGenerations.text = lib.mkMerge [
    (lib.mkBefore ''
      if [ "''${NIXOS_ACTION:-}" != test ]; then
    '')
    (lib.mkAfter ''
      fi
    '')
  ];

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelParams = [ "zswap.enabled=0" ];
  networking.hostName = "nixos";

  environment.etc."xdg/baloofilerc".text = ''
    [General]
    only basic indexing=true
  '';

  zramSwap = {
    enable = true;
    memoryPercent = 100;
    memoryMax = 4 * 1024 * 1024 * 1024;
    priority = 100;
  };

  swapDevices = [
    {
      device = "/var/swapfile";
      size = 32 * 1024;
      priority = 10;
    }
  ];

  # Keep the working account and its password until the new login is verified.
  users.mutableUsers = true;
  users.users.april = {
    isNormalUser = true;
    description = "April";
    home = "/home/april";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };

  system.stateVersion = "26.11";
}
