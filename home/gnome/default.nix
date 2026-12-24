{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.catppuccin) accent;
  families = import ../../appearance/font-settings.nix;
  windowControls = import ../../appearance/window-controls.nix;
  wallpapers = import ../../wallpapers {
    inherit lib pkgs;
    inherit (windowControls) variants;
    palette = lib.importJSON "${config.catppuccin.sources.palette}/palette.json";
  };
  userThemes = pkgs.gnomeExtensions.user-themes;
  extensions = [
    userThemes
    pkgs.gnomeExtensions.appindicator
    pkgs.gnomeExtensions.vitals
  ];
  downloadMeter = lib.importJSON ./download-meter/metadata.json;
  panelTheme = lib.importJSON ./panel-theme/metadata.json;
in

{
  imports = [
    ./console.nix
    ./flameshot.nix
    ./launchers.nix
    ./themes.nix
    ./theme-switcher.nix
  ];

  catppuccin.qt5ct.enable = true;
  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "Fusion";
    qt5ctSettings.Appearance.style = config.qt.style.name;
    qt6ctSettings.Appearance.style = config.qt.style.name;
  };

  home.packages = [ pkgs.gnome-tweaks ];
  home.pointerCursor = {
    enable = true;
    gtk.enable = true;
    size = 24;
  };

  dconf = {
    enable = true;
    settings = {
      "org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = [
          panelTheme.uuid
        ]
        ++ map (extension: extension.extensionUuid) extensions
        ++ [ downloadMeter.uuid ];
      };
      "org/gnome/shell/window-switcher".current-workspace-only = false;
      "org/gnome/desktop/wm/keybindings" = {
        switch-applications = [ "<Super>Tab" ];
        switch-applications-backward = [ "<Shift><Super>Tab" ];
        switch-windows = [ "<Alt>Tab" ];
        switch-windows-backward = [ "<Shift><Alt>Tab" ];
      };
      "org/gnome/shell/extensions/vitals" = {
        fixed-widths = false;
        hot-sensors = [
          "_processor_usage_"
          "_memory_usage_"
          "_storage_used_%_"
        ];
        icon-style = 1;
        include-public-ip = false;
        position-in-panel = 0;
        show-network = false;
        storage-path = "/";
      };
      "org/gnome/desktop/background" = {
        picture-uri = "file://${wallpapers}/${windowControls.variants.light}.png";
        picture-uri-dark = "file://${wallpapers}/${windowControls.variants.dark}.png";
      };
      "org/gnome/desktop/interface" = {
        accent-color = accent;
        clock-format = "12h";
        document-font-name = "${families.sans} 12";
        monospace-font-name = "${families.mono} 11";
      };
      "org/gnome/desktop/wm/preferences".button-layout = windowControls.layout;
    };
  };

  xdg = {
    enable = true;
    dataFile = {
      "gnome-shell/extensions/${downloadMeter.uuid}".source = ./download-meter;
    }
    // lib.listToAttrs (
      map (
        extension:
        lib.nameValuePair "gnome-shell/extensions/${extension.extensionUuid}" {
          source = "${extension}/share/gnome-shell/extensions/${extension.extensionUuid}";
        }
      ) extensions
    );
  };
}
