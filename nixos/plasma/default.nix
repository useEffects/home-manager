{
  config,
  lib,
  pkgs,
  ...
}:

let
  workspace = pkgs.kdePackages.plasma-workspace;
  start = pkgs.writeShellScript "start-catppuccin-plasma" ''
    config="''${XDG_CONFIG_HOME:-$HOME/.config}/catppuccin-plasma/defaults"
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/catppuccin-plasma"
    if [[ ! -r "$config/kdeglobals" || ! -d "$data/appearance/share/plasma" || ! -d "$data/panel/share/plasma" ]]; then
      printf 'The Catppuccin Plasma Home Manager profile is missing; select GNOME or stock Plasma.\n' >&2
      exit 1
    fi
    export CATPPUCCIN_PLASMA=1
    export XDG_CONFIG_DIRS="$config:''${XDG_CONFIG_DIRS:-/etc/xdg}"
    export XDG_DATA_DIRS="$data/appearance/share:$data/panel/share:$data/icons/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    exec ${workspace}/libexec/plasma-dbus-run-session-if-needed ${lib.getExe' workspace "startplasma-wayland"} "$@"
  '';
  session = pkgs.writeTextFile {
    name = "catppuccin-plasma-wayland-session";
    destination = "/share/wayland-sessions/catppuccin-plasma.desktop";
    passthru.providedSessions = [ "catppuccin-plasma" ];
    text = ''
      [Desktop Entry]
      Name=Catppuccin Plasma (Wayland)
      Comment=Plasma with the Lenovo Catppuccin panel and appearance
      Type=Application
      Exec=${start}
      DesktopNames=KDE
    '';
  };
in
{
  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = "gnome";
  services.displayManager.sessionPackages = [ session ];
  programs.kde-pim.enable = false;

  environment.systemPackages = [
    pkgs.kdePackages.aurorae
    pkgs.kdePackages.qtstyleplugin-kvantum
    (lib.lowPrio pkgs.libsForQt5.qtstyleplugin-kvantum)
    # The patch only removes outlines and shadows. This lives here because KDE
    # plugins must match KDE's Qt.
    (pkgs.klassy.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./klassy-flat.patch ];
    }))
  ];

  environment.etc."xdg/powerdevilrc".text = ''
    [AC][SuspendAndShutdown]
    # Turn off the display, not the running session.
    LidAction=64
    InhibitLidActionWhenExternalMonitorPresent=true
    AutoSuspendAction=0
    [AC][Display]
    LockBeforeTurnOffDisplay=false
  '';
}
