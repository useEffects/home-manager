{ pkgs }:

let
  design = import ../appearance/design.nix;
in
pkgs.replaceVars ./dock-layout.js {
  height = toString design.dock.height;
}
