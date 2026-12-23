{ config, ... }:

{
  imports = [
    ../common/gnome
    ./wallpaper.nix
  ];

  programs.firefox.configPath = "${config.xdg.configHome}/mozilla/firefox";

  xdg = {
    configFile."home-manager".source = ../..;
    mimeApps.defaultApplications = {
      "x-scheme-handler/ghapp" = "github-copilot-desktop.desktop";
      "x-scheme-handler/github-app" = "github-copilot-desktop.desktop";
    };
  };
}
