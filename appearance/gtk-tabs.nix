{
  lib,
  colors,
  accent,
  gtk4 ? false,
}:

let
  design = import ./design.nix;
  inherit (design.appTab) shadow radius;
  notebook = "notebook > header > tabs > tab";
  css = selectors: stroke: shade: opacity: ''
    ${lib.concatStringsSep ",\n" selectors} {
      border-radius: ${toString radius}px;
      box-shadow: inset 0 0 0 ${toString design.hairline}px ${stroke},
                  0 ${toString shadow.offset}px ${toString shadow.blur}px alpha(${shade}, ${toString opacity});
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
) colors.surface0 "#000000" shadow.neutralOpacity
+ css (
  [ "${notebook}:checked" ]
  ++ lib.optionals gtk4 [
    "${notebook}:checked:active"
    "tabbar tab:selected"
    "tabbar tab:selected:not(:active)"
  ]
) colors.${accent} colors.${accent} shadow.selectedOpacity
