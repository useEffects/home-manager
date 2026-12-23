{ lib, pkgs, ... }:

let
  # Use just the upstream release variant rather than building all 64 cursors.
  cursor =
    flavor: hash:
    let
      name = "catppuccin-${flavor}-pink-cursors";
      archive = pkgs.fetchzip {
        name = "${name}.zip";
        url = "https://github.com/catppuccin/cursors/releases/download/v2.0.0/${name}.zip";
        inherit hash;
      };
    in
    pkgs.runCommandLocal name { } ''
      mkdir -p "$out/share/icons"
      ln -s ${archive} "$out/share/icons/${name}"
    '';
in
{
  catppuccin = {
    enable = true;
    autoEnable = false;
    flavor = lib.mkDefault "mocha";
    accent = "pink";
    cursors.enable = true;
    sources.cursors = {
      mochaPink = cursor "mocha" "sha256-MNGs8g9DMECVl8pKdYhGisFlsK9WYFTFZ5my1Ys4S4A=";
      lattePink = cursor "latte" "sha256-YjWIEmcQJc3VIYesH5Or8Gm2V3Fj6bAl+eM1iznboQg=";
    };
    gtk.icon.enable = true;
  };
}
