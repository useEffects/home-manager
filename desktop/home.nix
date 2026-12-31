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
  inherit (import ../appearance/window-controls.nix) variants;
  kittyTabColors =
    variant:
    let
      colors = palette.${variant}.colors;
    in
    ''
      active_tab_background ${colors.${accent}.hex}
      active_tab_foreground ${palette.mocha.colors.crust.hex}
      inactive_tab_background ${colors.surface0.hex}
      inactive_tab_foreground ${colors.text.hex}
    '';
  appearance = import ./theme {
    inherit
      lib
      palette
      flavor
      accent
      ;
    pkgs = plasmaPkgs;
  };
  panel = import ./extensions/panel {
    inherit lib palette accent;
    pkgs = plasmaPkgs;
  };
  dockMigration = pkgs.writeTextDir "plasma/shells/org.kde.plasma.desktop/contents/updates/remove-office-dock.js" (
    builtins.readFile ./remove-office-dock.js
  );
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
  imports = [
    ./extensions/spectacle/spectacle.nix
    ./palette-switcher.nix
    ./spotlight.nix
  ];

  programs.firefox.profiles.default.userChrome = lib.mkAfter (
    import ./theme/firefox-chrome.nix { inherit lib palette accent; }
  );
  programs.kitty.settings.tab_powerline_style = lib.mkForce "round";

  # Retain the theme's transparent resize extent, not its visible shadow.
  gtk.gtk3.extraCss = lib.mkAfter ''
    .csd:not(.popup):not(.maximized):not(.fullscreen) > decoration {
      box-shadow: 0 0 36px transparent;
    }

    .csd.popup > decoration {
      box-shadow: none;
    }
  '';
  gtk.gtk4.extraCss = lib.mkAfter ''
    .background.csd:not(.maximized):not(.fullscreen) {
      box-shadow: 0 0 36px transparent;
    }
  '';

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
          # Plasma skips updates under XDG_DATA_HOME; append so the installed shell still wins.
          export XDG_DATA_DIRS="''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:${dockMigration}"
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
    }
    // lib.mapAttrs' (
      scheme: variant:
      lib.nameValuePair "kitty/${scheme}-theme.auto.conf" { text = lib.mkAfter (kittyTabColors variant); }
    ) (variants // { no-preference = variants.light; });
  xdg.dataFile = {
    "catppuccin-plasma/appearance".source = appearance.package;
    "catppuccin-plasma/panel".source = panel;
    # Keep the artwork path, but do not expose WhiteSur as a session-wide icon theme.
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
}
