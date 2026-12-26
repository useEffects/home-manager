{
  pkgs,
  lib,
  stylus,
  variants,
  accent,
}:

let
  userstyles = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "userstyles";
    rev = "e60d1fc2afd0f8e28598f06f6df9c8458fbbfbe5";
    hash = "sha256-3FhCJxEhr54lxtXDyuUrroWrOVl0aHGypta1vmxIHxs=";
  };
in
pkgs.runCommandLocal "catppuccin-stylus-catalog"
  {
    nativeBuildInputs = [
      pkgs.nodejs
      pkgs.unzip
    ];
  }
  ''
    # Compile with the same worker as the signed Stylus package.
    unzip -q ${stylus} 'js/*.js' -d stylus
    node ${./compile-stylus-catalog.cjs} "$PWD/stylus/js" ${userstyles} "$out" \
      ${lib.escapeShellArg variants.light} ${lib.escapeShellArg variants.dark} ${lib.escapeShellArg accent} \
      ${./gmail-compat.less}
  ''
