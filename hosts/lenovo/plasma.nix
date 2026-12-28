{
  config,
  lib,
  plasmaPkgs,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  appearance = import ../../nixos/plasma/appearance.nix {
    inherit
      lib
      palette
      flavor
      accent
      ;
    pkgs = plasmaPkgs;
  };
  panel = import ../../nixos/plasma/panel {
    inherit lib palette accent;
    pkgs = plasmaPkgs;
  };
  k = plasmaPkgs.kdePackages;
  quickSettingsQml = lib.makeSearchPath "lib/qt-6/qml" [
    k.bluedevil
    k.bluez-qt
    k.kcmutils
    k.kitemmodels
    k.plasma-nm
    k.plasma-pa
    k.powerdevil
  ];
in
{
  imports = [ ./plasma-theme-switcher.nix ];

  xdg.configFile =
    lib.mapAttrs' (
      name: source: lib.nameValuePair "catppuccin-plasma/defaults/${name}" { inherit source; }
    ) appearance.defaults
    // {
      "catppuccin-plasma/gtk/gtk-4.0/settings.ini".text = lib.generators.toINI { } {
        Settings.gtk-interface-color-scheme = if flavor == "latte" then "light" else "dark";
      };
      "plasma-workspace/env/10-catppuccin-qt.sh".text = ''
        if [ "''${CATPPUCCIN_PLASMA:-}" = 1 ]; then
          # Clear GNOME's Fusion override for D-Bus-activated apps too.
          export QT_STYLE_OVERRIDE=
          export QT_QPA_PLATFORMTHEME=kde
          # GTK reads later config directories last, then applies user settings.
          export XDG_CONFIG_DIRS="''${XDG_CONFIG_DIRS:-/etc/xdg}:''${XDG_CONFIG_HOME:-$HOME/.config}/catppuccin-plasma/gtk"
          export QML_IMPORT_PATH=${lib.escapeShellArg quickSettingsQml}''${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}
          # Qt searches this one first, so the panel's overlay wins over KDE's.
          export QML2_IMPORT_PATH=${panel}/lib/qml''${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}
        fi
      '';
      # KWin starts the lock screen with its own environment, so this picks the panel's.
      "systemd/user/plasma-kwin_wayland.service.d/lock-screen.conf".text = ''
        [Service]
        Environment=PLASMA_DEFAULT_SHELL=org.useeffects.catppuccin.desktop
      '';
    };
  xdg.dataFile = {
    "catppuccin-plasma/appearance".source = appearance.package;
    "catppuccin-plasma/panel".source = panel;
    "catppuccin-plasma/icons".source = plasmaPkgs.whitesur-icon-theme;
    # KDE's own service, pointed at the panel's power menu.
    "dbus-1/services/org.kde.LogoutPrompt.service".text = ''
      [D-BUS Service]
      Name=org.kde.LogoutPrompt
      Exec=${lib.getExe' pkgs.coreutils "env"} PLASMA_DEFAULT_SHELL=org.useeffects.catppuccin.desktop ${k.plasma-workspace}/libexec/ksmserver-logout-greeter
    '';
  };

  systemd.user.services.catppuccin-theme-switcher.Unit.ConditionEnvironment =
    "!XDG_CURRENT_DESKTOP=KDE";
  # KWin starts this 15" panel at 120%, which is too big; GNOME's 100% is too small.
  # Only the first login sets it, so System Settings has the last word.
  systemd.user.services.plasma-display-scale = {
    Unit = {
      Description = "Start Plasma at 110% display scale";
      ConditionEnvironment = "CATPPUCCIN_PLASMA=1";
      ConditionPathExists = "!%S/catppuccin-plasma/display-scale";
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      StateDirectory = "catppuccin-plasma";
      ExecStart = "${lib.getExe' k.libkscreen "kscreen-doctor"} output.eDP-1.scale.1.1";
      ExecStartPost = "${lib.getExe' pkgs.coreutils "touch"} %S/catppuccin-plasma/display-scale";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
