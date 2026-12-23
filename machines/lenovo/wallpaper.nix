{ ... }:

let
  wallpaper = "file://${../../wallpapers/catppuccin-wavy.jpg}";
in

{
  dconf.settings = {
    "org/gnome/desktop/background" = {
      picture-uri = wallpaper;
      picture-uri-dark = wallpaper;
    };
  };
}
