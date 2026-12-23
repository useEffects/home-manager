{ legacyPkgs, pkgs, ... }:

{
  home.packages = [
    legacyPkgs.texliveFull
    pkgs.slack
  ];
}
