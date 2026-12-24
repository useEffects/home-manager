{
  config,
  lib,
  pkgs,
  ...
}:
let
  families = import ../../../appearance/font-settings.nix;
in
{
  catppuccin.vscode.profiles.default = {
    enable = true;
    icons.enable = true;
  };
  programs.vscode = {
    enable = true;
    profiles.default = {
      extensions = import ./extensions.nix { inherit pkgs; };
      userSettings = lib.importJSON ./settings.json // {
        "editor.fontFamily" = "'${families.mono}', monospace";
        "terminal.integrated.fontFamily" = families.mono;
        "window.titleBarStyle" = "native";
        "window.autoDetectColorScheme" = true;
        "workbench.preferredDarkColorTheme" = "Catppuccin Mocha";
        "workbench.preferredLightColorTheme" = "Catppuccin Latte";
      };
    };
    mutableExtensionsDir = false;
  };
  home.file = {
    "${config.home.homeDirectory}/.vscode/argv.json" = {
      source = ./. + "/argv.json";
    };
  };
}
