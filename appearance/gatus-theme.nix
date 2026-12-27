{ lib, catppuccin }:

let
  inherit (catppuccin) accent flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  darkFlavor = if flavor == "latte" then "mocha" else flavor;

  theme =
    variant:
    let
      color =
        role:
        let
          inherit (palette.${variant}.colors.${role}.hsl) h s l;
        in
        "${toString h} ${toString (s * 100)}% ${toString (l * 100)}%";
    in
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (property: role: "    --${property}: ${color role};") {
        background = "crust";
        foreground = "text";
        card = "base";
        card-foreground = "text";
        popover = "mantle";
        popover-foreground = "text";
        primary = accent;
        primary-foreground = "base";
        secondary = "surface0";
        secondary-foreground = "text";
        muted = "mantle";
        muted-foreground = "subtext0";
        accent = "surface0";
        accent-foreground = "text";
        destructive = "red";
        destructive-foreground = "base";
        border = "surface0";
        input = "surface1";
        ring = accent;
      }
    );
in
{
  dark-mode = flavor != "latte";
  # Gatus loads its built-in stylesheet after custom.css.
  custom-css = ''
    html:root {
    ${theme "latte"}
    }
    html:root.dark {
    ${theme darkFlavor}
    }
  '';
}
