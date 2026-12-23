{
  imports = [
    ../common/gnome
    ./wallpaper.nix
  ];

  xdg = {
    configFile."home-manager".source = ../..;
    mimeApps.defaultApplications = {
      "x-scheme-handler/ghapp" = "github-copilot-desktop.desktop";
      "x-scheme-handler/github-app" = "github-copilot-desktop.desktop";
    };
  };
}
