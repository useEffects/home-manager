{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  color = name: palette.${flavor}.colors.${name}.hex;
  fastfetch = lib.getExe config.programs.fastfetch.package;
  blue = color "blue";
  pink = color "pink";
  # Use a light silver on Latte so the white arms remain distinct on its light base.
  white = color (if flavor == "latte" then "overlay0" else "text");
  row = type: label: {
    inherit type;
    key = label + lib.concatStrings (lib.replicate (8 - builtins.stringLength label) " ");
  };
in
{
  home.packages = [
    (pkgs.writeShellScriptBin "neofetch" ''
      exec ${fastfetch} "$@"
    '')
  ];

  programs.fastfetch = {
    enable = true;
    settings = {
      logo = {
        type = "builtin";
        source = "NixOS";
        padding.right = 3;
        color = {
          "1" = blue;
          "2" = pink;
          "3" = white;
          "4" = blue;
          "5" = pink;
          "6" = white;
        };
      };
      display = {
        brightColor = false;
        color = {
          keys = color "blue";
          title = color "pink";
          separator = color "overlay1";
        };
        separator = " : ";
      };
      modules = [
        "title"
        "separator"
        (row "os" "OS")
        (row "kernel" "Kernel")
        (row "uptime" "Uptime")
        (row "packages" "Packages")
        "break"
        (row "de" "Desktop")
        (row "wm" "Session")
        (row "terminal" "Terminal")
        (row "shell" "Shell")
        "break"
        (row "host" "Host")
        (row "cpu" "CPU")
        (row "gpu" "GPU")
        (row "memory" "Memory")
        ((row "disk" "Storage") // { folders = "/nix"; })
        (row "display" "Display")
      ];
    };
  };
}
