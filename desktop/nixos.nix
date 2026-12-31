{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent sources;
  design = import ../appearance/design.nix;
  inherit (import ../appearance/window-controls.nix) geometry variants;
  appTabs = import ./theme/tab-style.nix { inherit pkgs; };
  wallpapers = import ../wallpapers {
    inherit lib pkgs variants;
    palette = lib.importJSON "${sources.palette}/palette.json";
  };
  workspace = pkgs.kdePackages.plasma-workspace;
  start = pkgs.writeShellScript "start-catppuccin-plasma" ''
    config="''${XDG_CONFIG_HOME:-$HOME/.config}/catppuccin-plasma/defaults"
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/catppuccin-plasma"
    if [[ ! -r "$config/kdeglobals" || ! -d "$data/appearance/share/plasma" || ! -d "$data/panel/share/plasma" ]]; then
      printf 'The Office Shell Home Manager profile is missing; select another session.\n' >&2
      exit 1
    fi
    export CATPPUCCIN_PLASMA=1
    export XDG_CONFIG_DIRS="$config:''${XDG_CONFIG_DIRS:-/etc/xdg}"
    export XDG_DATA_DIRS="$data/appearance/share:$data/panel/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:/etc/office-shell"
    exec ${workspace}/libexec/plasma-dbus-run-session-if-needed ${lib.getExe' workspace "startplasma-wayland"} "$@"
  '';
  session = pkgs.writeTextFile {
    name = "catppuccin-plasma-wayland-session";
    destination = "/share/wayland-sessions/catppuccin-plasma.desktop";
    passthru.providedSessions = [ "catppuccin-plasma" ];
    text = ''
      [Desktop Entry]
      Name=Office Shell (Wayland)
      Comment=An office desktop built on KDE Plasma with Catppuccin
      Type=Application
      Exec=${start}
      DesktopNames=KDE
    '';
  };
in
{
  imports = [ ./extensions/spectacle/spectacle.nix ];

  services.desktopManager.plasma6.enable = true;
  nixpkgs.overlays = [
    (_: prev: {
      kdePackages = prev.kdePackages.overrideScope (
        _: kde: {
          # Plasma installs this output for legacy clients; keep Qt 6 Breeze stock.
          breeze = kde.breeze // {
            qt5 = appTabs.breeze5 kde.breeze;
          };
          plasma-pa = import ./extensions/audio/plasma-pa.nix { inherit (kde) plasma-pa; };
        }
      );
    })
  ];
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
    font = (import ../appearance/font-settings.nix).sans;
    fontSize = toString (import ../appearance/design.nix).text.label;
    background = "${wallpapers.lockScreen}/${flavor}.png";
  };
  programs.kde-pim.enable = false;

  # Use a new, stable path so profiles that ran office-dock.js run this update too.
  environment.etc."office-shell/plasma/shells/org.kde.plasma.desktop/contents/updates/remove-office-dock.js".source =
    ./remove-office-dock.js;

  # Klassy draws both Qt widgets and window frames and must match KDE's Qt.
  environment.systemPackages = [
    (pkgs.kdePackages.callPackage ./extensions/focus-outline { })
    (pkgs.klassy.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./theme/klassy-flat.patch
        (pkgs.replaceVars ./theme/klassy-popups.patch {
          padding = toString design.popover.padding;
          radius = toString design.popover.radius;
          tooltipRadius = toString design.radius.tile;
          hairline = toString design.hairline;
          shadowRadius = toString design.space.sm;
          passiveShadowOpacity = toString design.tone.track;
          activeShadowOpacity = toString design.tone.selected;
        })
        (pkgs.replaceVars ./theme/klassy-traffic-lights.patch {
          trafficLightDiameter = toString geometry.diameter;
          trafficLightPitch = toString geometry.pitch;
        })
        ./theme/klassy-tabs.patch
      ];
      postPatch = (old.postPatch or "") + appTabs.installHeader;
    }))
  ];
}
