{ config, lib, ... }:

let
  inherit (config.catppuccin) sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  makePalette =
    flavor:
    let
      color =
        name:
        let
          inherit (palette.${flavor}.colors.${name}) rgb;
        in
        lib.gvariant.mkTuple (
          map (channel: channel / 255.0) [
            rgb.r
            rgb.g
            rgb.b
          ]
        );
    in
    dict {
      foreground = color "text";
      background = color "base";
      colours = map color [
        "surface1"
        "red"
        "green"
        "yellow"
        "blue"
        "pink"
        "teal"
        "subtext1"
        "surface2"
        "red"
        "green"
        "yellow"
        "blue"
        "pink"
        "teal"
        "subtext0"
      ];
    };

  dict =
    values:
    lib.gvariant.mkArray (
      lib.mapAttrsToList (
        key: value: lib.gvariant.mkDictionaryEntry key (lib.gvariant.mkVariant value)
      ) values
    );
  liveryId = "a61fdcb2-1776-4d4d-a2c7-888f67b0a414";
in
{
  dconf.settings."org/gnome/Console" = {
    shell = [
      (lib.getExe config.programs.zsh.package)
      "-l"
    ];
    theme = "auto";
    livery = liveryId;
    custom-liveries = dict {
      ${liveryId} = dict {
        uuid = liveryId;
        name = "Catppuccin";
        night = makePalette "mocha";
        day = makePalette "latte";
      };
    };
  };
}
