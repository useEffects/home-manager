{ lib, plasmaPkgs, ... }:

let
  ini = lib.generators.toINI { };
  inherit (plasmaPkgs.kdePackages) milou plasma-workspace;
  spotlight = plasma-workspace.overrideAttrs (old: {
    pname = "office-spotlight";
    outputs = [ "out" ];
    separateDebugInfo = false;
    patches = (old.patches or [ ]) ++ [ ./extensions/spotlight/compact.patch ];
    buildInputs = (old.buildInputs or [ ]) ++ [ plasma-workspace ];
    cmakeFlags = [
      "-DQT_MAJOR_VERSION=6"
      "-DWORKSPACE_VERSION=${plasma-workspace.version}"
    ];
    postPatch = (old.postPatch or "") + ''
      # Build just KRunner against the installed Workspace libraries and reuse Milou's delegate.
      cp ${./extensions/spotlight/CMakeLists.txt} CMakeLists.txt
      cp ${milou}/lib/qt-6/qml/org/kde/milou/ResultDelegate.qml krunner/qml/SpotlightResultDelegate.qml
      substituteInPlace krunner/qml/SpotlightResultDelegate.qml \
        --replace-fail Kirigami.Units.iconSizes.smallMedium Kirigami.Units.iconSizes.small
    '';
    postInstall = "";
    postFixup = "";
  });
in
{
  xdg.configFile."catppuccin-plasma/defaults/krunnerrc".text = ini {
    General = {
      FreeFloating = true;
      RetainPriorSearch = false;
    };
  };
  xdg.configFile."systemd/user/plasma-krunner.service.d/office-spotlight.conf".text = ''
    [Service]
    ExecStart=
    ExecStart=${lib.getExe' spotlight "krunner"} --daemon
  '';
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
