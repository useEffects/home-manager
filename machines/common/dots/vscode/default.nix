{
  config,
  pkgs,
  ...
}:

{
  programs.vscode = {
    enable = true;
    profiles.default.extensions = import ./extensions.nix { inherit pkgs; };
    mutableExtensionsDir = false;
  };
  home.file = {
    "${config.xdg.configHome}/Code/User/settings.json" = {
      source = ./. + "/settings.json";
    };
    "${config.home.homeDirectory}/.vscode/argv.json" = {
      source = ./. + "/argv.json";
    };
  };
}
