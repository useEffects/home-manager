{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent;
  dark = flavor != "latte";
  themes = lib.genAttrs [ "mocha" "latte" ] (
    variant:
    import ../../appearance/gtk-theme.nix {
      inherit
        pkgs
        lib
        variant
        accent
        ;
    }
  );
  theme = themes.${flavor};
  families = import ../../appearance/font-settings.nix;
  icons = if dark then "Papirus-Dark" else "Papirus-Light";
  cursor = "catppuccin-${flavor}-${accent}-cursors";
  colorScheme = if dark then "dark" else "light";
  gtkDefaults = {
    gtk-theme-name = theme.name;
    gtk-font-name = "${families.sans} 11";
    gtk-icon-theme-name = icons;
    gtk-cursor-theme-name = cursor;
    gtk-cursor-theme-size = 24;
  };
  gnomeDefaults = {
    "gtk-theme" = theme.name;
    "color-scheme" = "prefer-${colorScheme}";
    "accent-color" = accent;
    "font-name" = "${families.sans} 11";
    "monospace-font-name" = "${families.mono} 11";
  };
  gtkIni = settings: lib.generators.toINI { } { Settings = gtkDefaults // settings; };
in
{
  environment.systemPackages = (lib.mapAttrsToList (_: item: item.package) themes) ++ [
    (pkgs.catppuccin-papirus-folders.override { inherit flavor accent; })
  ];

  environment.etc = {
    "xdg/gtk-3.0/settings.ini".text = gtkIni { gtk-application-prefer-dark-theme = dark; };
    "xdg/gtk-4.0/settings.ini".text = gtkIni { gtk-interface-color-scheme = colorScheme; };
  };

  services.displayManager.gdm.extraPackages = [ theme.package ];
  programs.dconf.profiles = {
    user.databases = [
      {
        settings."org/gnome/desktop/interface" = gnomeDefaults // {
          "icon-theme" = icons;
          "cursor-theme" = cursor;
        };
      }
    ];
    gdm.databases = [ { settings."org/gnome/desktop/interface" = gnomeDefaults; } ];
  };
}
