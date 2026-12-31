{
  lib,
  colors,
  accent,
  gtk4 ? false,
}:

let
  design = import ./design.nix;
  inherit (design.appTab) radius;
  notebook = "notebook > header > tabs > tab";
  # A zero-blur inset stroke leaves the tab allocation and focus outline unchanged.
  css = selectors: stroke: ''
    ${lib.concatStringsSep ",\n" selectors} {
      border-radius: ${toString radius}px;
      box-shadow: inset 0 0 0 ${toString design.hairline}px ${stroke};
    }
  '';
in
css (
  [ notebook ]
  ++ lib.optionals gtk4 [
    "${notebook}:active"
    "${notebook}:hover:not(:checked):not(:selected)"
    "tabbar tab"
    "tabbar tab:active"
    "tabbar tab:hover:not(:selected)"
  ]
) colors.surface0
+ css (
  [ "${notebook}:checked" ]
  ++ lib.optionals gtk4 [
    "${notebook}:checked:active"
    "tabbar tab:selected"
    "tabbar tab:selected:not(:active)"
  ]
) colors.${accent}
