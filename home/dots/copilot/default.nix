{
  config,
  lib,
  pkgs,
  ...
}:

let
  frameTheme = "${config.gtk.theme.name}-frame";
  frameThemeData = pkgs.writeTextDir "share/themes/${frameTheme}/gtk-3.0/gtk.css" config.gtk.gtk3.extraCss;
  launchDesktop = pkgs.writeShellScript "launch-catppuccin-copilot" ''
    export APPIMAGE_GTK_THEME=${lib.escapeShellArg frameTheme}
    export XDG_DATA_DIRS="${frameThemeData}/share:${config.gtk.theme.package}/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    exec github-copilot-desktop "$@"
  '';
in
{
  programs.github-copilot-cli = {
    enable = true;
    # Keep the existing CLI installation and let it still save other preferences.
    package = null;
    mutableSettings = true;
    settings = {
      beep = false;
      beepOnSchedule = false;
      theme = "default";
      transparentBackground = true;
    };
  };

  home.packages = with pkgs; [
    wl-clipboard
    xclip
  ];
  home.sessionVariables.COPILOT_TELEMETRY_DISABLED = "true";
  systemd.user.sessionVariables.COPILOT_TELEMETRY_DISABLED = "true";

  xdg.desktopEntries.github-copilot-desktop = {
    name = "GitHub Copilot";
    icon = "github-copilot-desktop";
    exec = "${launchDesktop} %u";
    categories = [ "Development" ];
    mimeType = [
      "x-scheme-handler/github-app"
      "x-scheme-handler/ghapp"
      "x-scheme-handler/gh"
    ];
    settings = {
      StartupWMClass = "github";
      TryExec = "github-copilot-desktop";
    };
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/ghapp" = "github-copilot-desktop.desktop";
      "x-scheme-handler/github-app" = "github-copilot-desktop.desktop";
    };
  };

  home.file.".copilot/mcp-config.json".text = builtins.toJSON {
    mcpServers.whatsapp_business_tools = {
      type = "http";
      url = "https://mcp.facebook.com/whatsapp_business_tools";
      tools = [ "*" ];
    };
  };
}
