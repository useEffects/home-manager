{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  appearance = import ./appearance.nix {
    inherit
      lib
      pkgs
      palette
      flavor
      accent
      ;
  };
  panel = import ./panel { inherit lib pkgs palette; };
  quickSettingsQml = lib.makeSearchPath "lib/qt-6/qml" (
    with pkgs.kdePackages;
    [
      bluez-qt
      plasma-nm
      plasma-pa
      powerdevil
      qtdeclarative
    ]
  );
in
{
  services.desktopManager.plasma6.enable = true;
  services.displayManager.defaultSession = "gnome";
  programs.kde-pim.enable = false;

  environment.systemPackages = [
    appearance.package
    panel
    pkgs.kdePackages.aurorae
    pkgs.kdePackages.qtstyleplugin-kvantum
    (lib.lowPrio pkgs.libsForQt5.qtstyleplugin-kvantum)
  ];

  environment.etc =
    lib.mapAttrs' (
      file: source: lib.nameValuePair "xdg/${file}" { inherit source; }
    ) appearance.defaults
    // {
      "xdg/kde-mimeapps.list".text = ''
        [Default Applications]
        inode/directory=org.kde.dolphin.desktop;
        [Removed Associations]
        inode/directory=org.gnome.Nautilus.desktop;
      '';
      "xdg/plasma-workspace/env/10-catppuccin-qt.sh".text = ''
        # Plasma imports set variables from these scripts, not shell unsets.
        export QT_STYLE_OVERRIDE=kvantum
        export QT_QPA_PLATFORMTHEME=kde
        export QML_IMPORT_PATH=${lib.escapeShellArg quickSettingsQml}''${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}
      '';
      "xdg/powerdevilrc".text = ''
        [AC][SuspendAndShutdown]
        # Turn off the display, not the running session.
        LidAction=64
        InhibitLidActionWhenExternalMonitorPresent=true
        AutoSuspendAction=0
        [AC][Display]
        LockBeforeTurnOffDisplay=false
      '';
    };
}
