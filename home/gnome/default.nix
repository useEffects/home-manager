{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (config.catppuccin) accent;
  families = import ../../appearance/font-settings.nix;
  wallpaper = "file://${../../wallpapers/catppuccin-wavy.jpg}";
  userThemes = pkgs.gnomeExtensions.user-themes;
  extensions = [
    userThemes
    pkgs.gnomeExtensions.appindicator
    pkgs.gnomeExtensions.vitals
  ];
in

{
  imports = [
    ./console.nix
    ./launchers.nix
    ./themes.nix
    ./theme-switcher.nix
  ];

  catppuccin.qt5ct.enable = true;
  qt = {
    enable = true;
    platformTheme.name = "qtct";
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
        enabled-extensions = map (extension: extension.extensionUuid) extensions;
      };
      "org/gnome/shell/extensions/vitals" = {
        hot-sensors = [
          "_processor_usage_"
          "_memory_usage_"
          "__network-rx_max__"
          "__network-tx_max__"
          "_storage_used_"
        ];
        include-public-ip = false;
        storage-path = "/";
      };
      "org/gnome/desktop/background" = {
        picture-uri = wallpaper;
        picture-uri-dark = wallpaper;
      };
      "org/gnome/desktop/interface" = {
        accent-color = accent;
        document-font-name = "${families.sans} 12";
        monospace-font-name = "${families.mono} 11";
      };
      "org/gnome/desktop/wm/preferences".button-layout = ":minimize,maximize,close";
    };
  };

  xdg = {
    enable = true;
    dataFile = lib.listToAttrs (
      map (
        extension:
        lib.nameValuePair "gnome-shell/extensions/${extension.extensionUuid}" {
          source = "${extension}/share/gnome-shell/extensions/${extension.extensionUuid}";
        }
      ) extensions
    );
  };
}
