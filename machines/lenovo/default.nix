{ config, ... }:

{
  imports = [ ./wallpaper.nix ];

  programs.firefox = {
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    profiles.default.path = "ucncyzgx.default";
  };
  # Apply the theme to the existing profile without replacing Firefox's registry.
  home.file."${config.programs.firefox.configPath}/profiles.ini".enable = false;

  xdg = {
    configFile."home-manager".source = ../..;
    mimeApps.defaultApplications = {
      "x-scheme-handler/ghapp" = "github-copilot-desktop.desktop";
      "x-scheme-handler/github-app" = "github-copilot-desktop.desktop";
    };
  };
}
