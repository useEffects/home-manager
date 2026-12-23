{ config, lib, ... }:

let
  families = import ../../../appearance/font-settings.nix;
in
{
  catppuccin.kitty.enable = true;
  programs.kitty = {
    enable = true;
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
      wayland_titlebar_color = "background";
    };
  };
}
