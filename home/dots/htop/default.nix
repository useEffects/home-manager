{ config, ... }:

{
  programs.htop = {
    enable = true;
    # Use htop's Light Terminal / Default presets with the terminal's Catppuccin ANSI colors.
    settings.color_scheme = if config.catppuccin.flavor == "latte" then 3 else 0;
  };
}
