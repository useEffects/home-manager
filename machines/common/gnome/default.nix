{
  config,
  pkgs,
  lib,
  ...
}:

let
  flavor = "mocha";
  accent = "pink";
  size = "standard";
  tweaks = [
    "rimless"
    "normal"
  ];
  themeName = "catppuccin-${flavor}-${accent}-${size}+${lib.concatStringsSep "," tweaks}";
  userThemes = pkgs.gnomeExtensions.user-themes;
  extensions = [
    userThemes
    pkgs.gnomeExtensions.appindicator
  ];
in

{
  home.packages = [ pkgs.gnome-tweaks ];

  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = themeName;
      package = pkgs.catppuccin-gtk.override {
        variant = flavor;
        accents = [ accent ];
        inherit size tweaks;
      };
    };
    gtk4.theme = config.gtk.theme;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.catppuccin-papirus-folders.override {
        inherit flavor accent;
      };
    };
  };

  dconf = {
    enable = true;
    settings = {
      "org/gnome/shell" = {
        disable-user-extensions = false;
        enabled-extensions = map (extension: extension.extensionUuid) extensions;
      };
      "org/gnome/shell/extensions/user-theme".name = themeName;
      "org/gnome/desktop/wm/preferences".button-layout = ":minimize,maximize,close";
    };
  };

  xdg = {
    enable = true;
    dataFile =
      {
        "themes/${themeName}".source = "${config.gtk.theme.package}/share/themes/${themeName}";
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
