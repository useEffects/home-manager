{ config, lib, ... }:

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
in
{
  imports = [
    ./albion-online.nix
    ./legacy-home.nix
    ./plasma.nix
  ];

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
