{
  pkgs,
  lib,
  variant,
  accent,
}:

let
  size = "standard";
  tweaks = [
    "rimless"
    "normal"
  ];
in
{
  name = "catppuccin-${variant}-${accent}-${size}+${lib.concatStringsSep "," tweaks}";
  package = pkgs.catppuccin-gtk.override {
    inherit variant size tweaks;
    accents = [ accent ];
  };
}
