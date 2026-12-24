{
  config,
  lib,
  pkgs,
  ...
}:

let
  families = import ../../../appearance/font-settings.nix;
  windowControls = import ../../../appearance/window-controls.nix;
  inherit (config.catppuccin) flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
in
{
  catppuccin.kitty.enable = true;
  programs.kitty = {
    enable = true;
    package = import ./package.nix {
      inherit
        lib
        pkgs
        palette
        windowControls
        ;
    };
    autoThemeFiles = {
      dark = "Catppuccin-Mocha";
      light = "Catppuccin-Latte";
      noPreference = "Catppuccin-Latte";
    };
    settings = {
      font_family = families.mono;
      font_size = 14;
      shell = lib.getExe config.programs.zsh.package;
      tab_bar_min_tabs = 1;
      tab_bar_edge = "bottom";
      tab_bar_style = "powerline";
      tab_powerline_style = "slanted";
      tab_title_template = "{title}{' :{}:'.format(num_windows) if num_windows > 1 else ''}";
      wayland_titlebar_color = palette.${flavor}.colors.${windowControls.frameColor}.hex;
    };
  };
}
