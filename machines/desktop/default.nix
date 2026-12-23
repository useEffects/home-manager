{ legacyPkgs, pkgs, ... }:

{
  imports = [ ../common/gnome ];
  home.packages = [
    legacyPkgs.texliveFull
    pkgs.slack
  ];
}
