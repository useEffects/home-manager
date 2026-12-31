{
  config,
  lib,
  pkgs,
  plasmaPkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  colors = palette.${flavor}.colors;
  # Vitals names the Intel coretemp package-id-0 reading "Processor 0".
  cpuTemperature = "_temperature_processor_0_";
  # Latte's bright accents need darker ink on the light panel.
  inkScale = if flavor == "latte" then 0.52 else 1.0;
  temperatureColor =
    threshold: role:
    let
      inherit (colors.${role}.rgb) r g b;
      channels = lib.concatMapStringsSep " " (channel: toString (inkScale * channel / 255.0)) [
        r
        g
        b
      ];
    in
    "${toString threshold} ${channels} sensor:${cpuTemperature}";
  inherit (import ./cooling-settings.nix) fanMode coolingMode;
  coolingStatus = pkgs.writeShellApplication {
    name = "lenovo-cooling-status";
    text = ''
      if ! read -r mode < ${fanMode}; then
        echo 'Lenovo firmware cooling mode is unavailable.' >&2
        exit 1
      fi
      printf 'Firmware fan mode: %s (configured: %s)\n' "$mode" ${coolingMode}
      status=0
      if [[ "$mode" != ${coolingMode} ]]; then
        echo 'The firmware has not retained the configured cooling mode.' >&2
        status=1
      fi

      for monitor in /sys/class/hwmon/hwmon*; do
        if [[ -r "$monitor/name" && $(<"$monitor/name") == coretemp &&
              -r "$monitor/temp1_input" ]]; then
          temperature=$(<"$monitor/temp1_input")
          if [[ "$temperature" =~ ^[0-9]+$ ]]; then
            printf 'CPU package: %d C\n' "$((temperature / 1000))"
            exit "$status"
          fi
        fi
      done
      echo 'CPU package temperature is unavailable.' >&2
      exit 1
    '';
  };
in
{
  imports = [
    ../../desktop/home.nix
    ../../home/dots/onlyoffice
    ./albion-online.nix
    ./legacy-home.nix
    ./mediamtx.nix
  ];

  home.packages = [
    coolingStatus
    pkgs.opencode-desktop
    (pkgs.callPackage ./claude-desktop.nix { })
    pkgs.chatgpt
    pkgs.codex
    # Use the profile's XDG defaults, leaving the user's KConfig files writable.
    (pkgs.writeTextDir "etc/xdg/baloofilerc" ''
      [General]
      only basic indexing=true
    '')
    (pkgs.writeTextDir "etc/xdg/powerdevilrc" ''
      [AC][SuspendAndShutdown]
      # Turn off the display, not the running session.
      LidAction=64
      InhibitLidActionWhenExternalMonitorPresent=true
      AutoSuspendAction=0
      [AC][Display]
      LockBeforeTurnOffDisplay=false
    '')
  ];

  # KWin starts this 15" panel at 120%, which is too big; GNOME's 100% is too small.
  # Only the first login sets it, so System Settings has the last word.
  systemd.user.services.plasma-display-scale = {
    Unit = {
      Description = "Start Plasma at 110% display scale";
      ConditionEnvironment = "CATPPUCCIN_PLASMA=1";
      ConditionPathExists = "!%S/catppuccin-plasma/display-scale";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      StateDirectory = "catppuccin-plasma";
      ExecStart = "${lib.getExe' plasmaPkgs.kdePackages.libkscreen "kscreen-doctor"} output.eDP-1.scale.1.1";
      ExecStartPost = "${lib.getExe' pkgs.coreutils "touch"} %S/catppuccin-plasma/display-scale";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  dconf.settings."org/gnome/shell/extensions/vitals" = {
    hot-sensors = lib.mkBefore [ cpuTemperature ];
    show-temperature = true;
    unit = 0;
    temperature-colors = [
      (temperatureColor 0 "green")
      (temperatureColor 65 "yellow")
      (temperatureColor 80 "red")
    ];
  };
}
