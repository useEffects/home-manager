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
  leetcode = pkgs.fetchFromGitHub {
    owner = "ItIsUday";
    repo = "leetcode-catppuccin";
    rev = "d0ac71ae1d79c3ffc9e5ad41b2dd0c1a6b0a562d";
    hash = "sha256-pKS21PzDa9xqrEyehmu+BKIk8SECtULUGM139NpqjPA=";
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
      ${leetcode} ${./gmail-compat.less}
  ''
