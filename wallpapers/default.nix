{
  lib,
  pkgs,
  palette,
  variants,
}:

let
  preview = lib.splitString "<svg " (builtins.readFile ./wavy.html);
  artwork = lib.splitString "</svg>" (lib.last preview);
  svg =
    assert lib.assertMsg (
      builtins.length preview == 2 && builtins.length artwork == 2
    ) "The ribbon wallpaper preview must contain one inline SVG.";
    "<svg ${lib.head artwork}</svg>";
  render =
    _: flavor:
    let
      colors = lib.mapAttrs (_: color: color.hex) palette.${flavor}.colors;
      painted = builtins.replaceStrings (map (role: "var(--${role})") (
        builtins.attrNames colors
      )) (builtins.attrValues colors) svg;
      source =
        assert lib.assertMsg (!lib.hasInfix "var(--" painted) "Unresolved color in ${flavor} wallpaper.";
        pkgs.writeText "catppuccin-ribbon-${flavor}.svg" painted;
    in
    ''
      rsvg-convert --width 3840 --height 2160 --output "$out/${flavor}.png" ${source}
    '';
in
pkgs.runCommandLocal "catppuccin-wallpapers"
  {
    nativeBuildInputs = [ pkgs.librsvg ];
  }
  ''
    mkdir -p "$out"
    ${lib.concatStrings (lib.mapAttrsToList render variants)}
  ''
