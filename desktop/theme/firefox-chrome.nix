{
  lib,
  palette,
  accent,
}:
let
  design = import ../../appearance/design.nix;
  inherit (import ../../appearance/window-controls.nix) variants;
  hairline = toString design.hairline;
in
''
  #navigator-toolbox {
    --tab-box-shadow-selected: none;
  }

  menupopup, panel {
    --panel-box-shadow: none;
    --panel-box-shadow-margin: 0px;
  }

  .urlbar, #searchbar, .urlbarView {
    --urlbar-background-box-shadow-open: none !important;
  }
''
+ lib.concatStringsSep "\n" (
  lib.mapAttrsToList (
    scheme: variant:
    let
      colors = palette.${variant}.colors;
      primary = colors.${accent}.hex;
    in
    ''
      @media (prefers-color-scheme: ${scheme}) and (forced-colors: none) {
        #tabbrowser-tabs .tab-background {
          --tab-border: ${hairline}px solid;
          --tab-border-radius: ${toString design.radius.control}px;
          --tab-outline-offset: -${hairline}px;
          --tab-border-color: ${colors.surface0.hex};
          --tab-border-color-hover: var(--tab-border-color);
          --tab-border-color-selected: ${primary};
        }
      }
    ''
  ) variants
)
