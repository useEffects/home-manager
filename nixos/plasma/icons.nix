# Google's Material Symbols (the stock Pixel set) for every status and action
# glyph, on top of macOS-style apps and folders tinted with the accent.
{
  lib,
  pkgs,
  palette,
  accent,
}:

let
  inherit (import ../../appearance/design.nix) icon;
  # Weight 600 stays legible at 14-16 px.
  symbols = pkgs.fetchzip {
    url = "https://registry.npmjs.org/@material-symbols/svg-600/-/svg-600-0.51.0.tgz";
    hash = "sha256-GmAg8hAQuImJW9gvEx+he/i5zfWsze03/MMttrO1njA=";
  };
  colors =
    variant:
    pkgs.writeText "icon-colors-${variant}.json" (
      builtins.toJSON (
        lib.mapAttrs (_: color: color.hex) palette.${variant}.colors
        // {
          shade = palette.mocha.colors.crust.hex;
        }
      )
    );
in
name: variant: ''
  python3 ${./icons.py} "$out/share/icons/${name}" ${symbols}/rounded \
    ${pkgs.whitesur-icon-theme}/share/icons/WhiteSur-${
      if variant == "latte" then "light" else "dark"
    } \
    ${./icons.json} ${colors variant} ${accent} ${toString icon.toolbar}
''
