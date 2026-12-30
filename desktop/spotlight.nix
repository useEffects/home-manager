{ lib, plasmaPkgs, ... }:

let
  ini = lib.generators.toINI { };
  inherit (plasmaPkgs.kdePackages) plasma-workspace;
in
{
  xdg.configFile."catppuccin-plasma/defaults/krunnerrc".text = ini {
    General = {
      FreeFloating = true;
      RetainPriorSearch = false;
    };
  };
  # KGlobalAccel reads shortcut defaults from the desktop entry, not XDG config overlays.
  xdg.dataFile."kglobalaccel/org.kde.krunner.desktop".source =
    plasmaPkgs.runCommand "krunner-spotlight-shortcut.desktop" { }
      ''
        substitute ${plasma-workspace}/share/kglobalaccel/org.kde.krunner.desktop "$out" \
          --replace-fail 'X-KDE-Shortcuts=Alt+Space,Alt+F2,Search' \
                         'X-KDE-Shortcuts=Meta+Space,Alt+Space,Alt+F2,Search'
        chmod +x "$out"
      '';
}
