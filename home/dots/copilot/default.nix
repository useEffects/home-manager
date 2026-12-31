{
  config,
  lib,
  pkgs,
  ...
}:

let
  frameTheme = "${config.gtk.theme.name}-frame";
  frameThemeData = pkgs.writeTextDir "share/themes/${frameTheme}/gtk-3.0/gtk.css" config.gtk.gtk3.extraCss;
  followGtkTheme = pkgs.stdenv.mkDerivation {
    name = "copilot-gtk-theme-module";
    src = pkgs.replaceVars ./follow-gtk-theme.c {
      darkCss = toString config.xdg.dataFile."catppuccin/gtk-3.0/dark.css".source;
      lightCss = toString config.xdg.dataFile."catppuccin/gtk-3.0/light.css".source;
    };
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.gtk3 ];
    buildPhase = ''
      "$CC" -shared -fPIC -Wl,--as-needed -o follow-gtk-theme.so -x c "$src" $(pkg-config --cflags --libs gtk+-3.0)
    '';
    installPhase = ''
      install -Dm644 follow-gtk-theme.so "$out/lib/follow-gtk-theme.so"
    '';
  };
  launchDesktop = pkgs.writeShellScript "launch-catppuccin-copilot" ''
    export APPIMAGE_GTK_THEME=${lib.escapeShellArg frameTheme}
    export XDG_DATA_DIRS="${frameThemeData}/share:${config.gtk.theme.package}/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    # Plasma uses the palette from the active Home Manager profile.
    if [ "''${CATPPUCCIN_PLASMA:-}" != 1 ]; then
      export GTK3_MODULES="${followGtkTheme}/lib/follow-gtk-theme.so''${GTK3_MODULES:+:$GTK3_MODULES}"
    fi
    exec github-copilot-desktop "$@"
  '';
  # The app's own icon, by path so that no icon theme replaces it.
  icon = "${config.home.profileDirectory}/share/pixmaps/github-copilot-desktop.png";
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
    inherit icon;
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

  # KDE finds a window's icon by its app ID, which is "github" here.
  xdg.desktopEntries.github = {
    name = "GitHub Copilot";
    inherit icon;
    exec = "${launchDesktop} %u";
    noDisplay = true;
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
