{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) accent flavor sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  colors = palette.${flavor}.colors;
  windowControls = import ../../appearance/window-controls.nix;
  shortcut = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/flameshot/";
  launch = pkgs.writeShellScript "flameshot-session" ''
    if [[ -n "''${WAYLAND_DISPLAY:-}" ]]; then
      export QT_QPA_PLATFORM=wayland
    fi
    exec ${lib.getExe config.services.flameshot.package} "$@"
  '';
in
{
  services.flameshot = {
    enable = true;
    settings.General = {
      uiColor = colors.${accent}.hex;
      contrastUiColor =
        if flavor == windowControls.variants.light then colors.text.hex else colors.crust.hex;
      drawColor = colors.red.hex;
      showStartupLaunchMessage = false;
    };
  };
  systemd.user.services.flameshot.Service.ExecStart = lib.mkForce "${launch}";

  dconf.settings = {
    "org/gnome/shell/keybindings".show-screenshot-ui = [
      "Print"
      "XF86SelectiveScreenshot"
      "<Super>Print"
    ];
    "org/gnome/settings-daemon/plugins/media-keys".custom-keybindings = lib.mkAfter [ shortcut ];
    "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/flameshot" = {
      name = "Flameshot";
      binding = "<Super><Shift>s";
      command = "${launch} gui";
    };
  };
}
