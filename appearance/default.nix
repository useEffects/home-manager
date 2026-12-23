{ pkgs, ... }:

let
  # Use just the upstream release variant rather than building all 64 cursors.
  cursorName = "catppuccin-mocha-pink-cursors";
  cursorArchive = pkgs.fetchzip {
    name = "${cursorName}.zip";
    url = "https://github.com/catppuccin/cursors/releases/download/v2.0.0/${cursorName}.zip";
    hash = "sha256-MNGs8g9DMECVl8pKdYhGisFlsK9WYFTFZ5my1Ys4S4A=";
  };
in
{
  catppuccin = {
    enable = true;
    autoEnable = false;
    flavor = "mocha";
    accent = "pink";
    cursors.enable = true;
    sources.cursors.mochaPink = pkgs.runCommandLocal cursorName { } ''
      mkdir -p "$out/share/icons"
      ln -s ${cursorArchive} "$out/share/icons/${cursorName}"
    '';
    gtk.icon.enable = true;
  };
}
