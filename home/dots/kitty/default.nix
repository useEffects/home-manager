{
  config,
  lib,
  pkgs,
  ...
}:

let
  design = import ../../../appearance/design.nix;
  families = import ../../../appearance/font-settings.nix;
  windowControls = import ../../../appearance/window-controls.nix;
  inherit (config.catppuccin) sources;
  windowStyle = windowControls.forVariant (lib.importJSON "${sources.palette}/palette.json");
in
{
  catppuccin.kitty.enable = true;
  programs.kitty = {
    enable = true;
    package = import ./package.nix {
      inherit
        lib
        pkgs
        windowControls
        windowStyle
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
      # Kitty takes points and applies display scaling itself (96 DPI at 100%).
      window_padding_width = design.popover.padding * 72 / 96.0;
      shell = lib.getExe config.programs.zsh.package;
      remember_window_size = false;
      initial_window_width = 1440;
      initial_window_height = 900;
      tab_bar_min_tabs = 1;
      tab_bar_edge = "bottom";
      tab_bar_style = "powerline";
      tab_powerline_style = "slanted";
      tab_title_template = "{title}{' :{}:'.format(num_windows) if num_windows > 1 else ''}";
      # The patched renderer maps both system appearances to the shared frame colors.
      wayland_titlebar_color = "system";
    };
    extraConfig = "geninclude ${./window-size.py}";
  };
}
