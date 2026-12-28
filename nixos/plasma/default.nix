{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent sources;
  inherit (import ../../appearance/window-controls.nix) geometry variants;
  wallpapers = import ../../wallpapers {
    inherit lib pkgs variants;
    palette = lib.importJSON "${sources.palette}/palette.json";
  };
  workspace = pkgs.kdePackages.plasma-workspace;
  start = pkgs.writeShellScript "start-catppuccin-plasma" ''
    config="''${XDG_CONFIG_HOME:-$HOME/.config}/catppuccin-plasma/defaults"
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/catppuccin-plasma"
    if [[ ! -r "$config/kdeglobals" || ! -d "$data/appearance/share/plasma" || ! -d "$data/panel/share/plasma" ]]; then
      printf 'The Catppuccin Plasma Home Manager profile is missing; select another session.\n' >&2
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
  services.displayManager = {
    gdm.enable = lib.mkForce false;
    sddm = {
      enable = true;
      settings.Theme = {
        CursorTheme = "catppuccin-${flavor}-${accent}-cursors";
        CursorSize = 24;
      };
    };
    defaultSession = "catppuccin-plasma";
    sessionPackages = [ session ];
  };
  catppuccin.sddm = {
    enable = true;
    font = (import ../../appearance/font-settings.nix).sans;
    fontSize = toString (import ../../appearance/design.nix).text.label;
    background = "${wallpapers.lockScreen}/${flavor}.png";
  };
  programs.kde-pim.enable = false;

  # Klassy draws both Qt widgets and window frames and must match KDE's Qt.
  environment.systemPackages = [
    (pkgs.kdePackages.callPackage ./focus-outline { })
    (pkgs.klassy.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./klassy-flat.patch
        (pkgs.replaceVars ./klassy-traffic-lights.patch {
          trafficLightDiameter = toString geometry.diameter;
          trafficLightPitch = toString geometry.pitch;
        })
      ];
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
