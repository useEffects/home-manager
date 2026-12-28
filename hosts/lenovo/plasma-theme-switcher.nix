{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../../appearance/window-controls.nix) variants;
  palette = lib.importJSON "${config.catppuccin.sources.palette}/palette.json";
  wallpapers = import ../../wallpapers {
    inherit
      lib
      pkgs
      palette
      variants
      ;
  };
  homeFlavorFile = "${config.xdg.stateHome}/home-manager/theme-flavor";
  switcher = pkgs.writeShellApplication {
    name = "plasma-catppuccin";
    text = ''
      if [[ "''${CATPPUCCIN_PLASMA:-}" != 1 ]]; then
        printf 'Run this command in the Catppuccin Plasma session.\n' >&2
        exit 1
      fi
      if [[ $# != 1 ]] || [[ "$1" != mocha && "$1" != latte && "$1" != --reconcile ]]; then
        printf 'Usage: plasma-catppuccin mocha|latte\n' >&2
        exit 2
      fi

      fail() {
        printf '%s\n' "$1" >&2
        if ! ${lib.getExe pkgs.libnotify} 'Catppuccin Plasma' "$1"; then
          printf 'Could not show the palette notification.\n' >&2
        fi
        exit 1
      }

      if [[ -z "''${XDG_RUNTIME_DIR:-}" ]] || ! exec 9>"$XDG_RUNTIME_DIR/plasma-catppuccin.lock"; then
        fail 'Could not open the palette switch lock.'
      fi
      if ! ${lib.getExe' pkgs.util-linux "flock"} --nonblock 9; then
        fail 'Could not acquire the palette switch lock; another switch may be in progress.'
      fi

      state=${lib.escapeShellArg homeFlavorFile}
      systemFlavor=/run/current-system/etc/catppuccin/flavor
      if [[ ! -r "$state" || ! -r "$systemFlavor" ]]; then
        fail 'The active Home Manager profile or booted NixOS generation is missing its palette marker.'
      fi
      current=$(<"$state")
      systemCurrent=$(<"$systemFlavor")
      if [[ "$current" != mocha && "$current" != latte ]] ||
        [[ "$systemCurrent" != mocha && "$systemCurrent" != latte ]]; then
        fail 'The active Home Manager or NixOS palette is not Mocha or Latte.'
      fi
      variant="$1"
      if [[ "$1" == --reconcile ]]; then
        variant="$current"
      fi

      profile=${lib.escapeShellArg "${config.xdg.stateHome}/nix/profiles/home-manager"}
      if [[ ! -e "$profile/gen-version" ]]; then
        profile=${lib.escapeShellArg "/nix/var/nix/profiles/per-user/${config.home.username}/home-manager"}
      fi
      generation="$profile"
      systemGeneration=/nix/var/nix/profiles/system
      if [[ "$variant" == latte ]]; then
        generation="$generation/specialisation/latte"
        systemGeneration="$systemGeneration/specialisation/latte"
      fi
      homeTarget="$generation/home-files/"${lib.escapeShellArg (lib.removePrefix "${config.home.homeDirectory}/" homeFlavorFile)}
      if [[ ! -x "$generation/activate" || ! -r "$homeTarget" || "$(<"$homeTarget")" != "$variant" ]]; then
        fail "The Home Manager profile does not contain a valid $variant activation."
      fi
      systemTarget="$systemGeneration/etc/catppuccin/flavor"
      if [[ ! -x "$systemGeneration/bin/switch-to-configuration" || ! -r "$systemTarget" || "$(<"$systemTarget")" != "$variant" ]]; then
        fail "The NixOS profile does not contain a valid $variant activation."
      fi

      switch_system() {
        ${lib.getExe' pkgs.systemd "systemctl"} --system --no-ask-password start "catppuccin-theme@$1.service" || return 1
        if [[ ! -r "$systemFlavor" || "$(<"$systemFlavor")" != "$1" ]]; then
          printf 'NixOS did not report the %s palette after activation.\n' "$1" >&2
          return 1
        fi
      }

      restore_and_fail() {
        if [[ ! -r "$systemFlavor" || "$(<"$systemFlavor")" != "$systemCurrent" ]] &&
          ! switch_system "$systemCurrent"; then
          fail "$1 Could not restore the system's $systemCurrent palette."
        fi
        fail "$1 The system palette is $systemCurrent."
      }

      if [[ "$systemCurrent" != "$variant" ]] && ! switch_system "$variant"; then
        restore_and_fail "NixOS could not switch to $variant. Home Manager was not changed."
      fi
      if [[ "$1" == --reconcile ]]; then
        exit 0
      fi
      if [[ "$current" != "$variant" ]] &&
        { ! "$generation/activate" --driver-version 1 9>&- ||
          [[ ! -r "$state" || "$(<"$state")" != "$variant" ]]; }; then
        restore_and_fail "Home Manager could not activate $variant."
      fi

      if ! plasma-apply-lookandfeel --apply "org.useeffects.catppuccin.$variant" ||
        ! plasma-apply-wallpaperimage "${wallpapers.desktop}/$variant.png" ||
        ! kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image ||
        ! kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
          --group org.kde.image --group General --key Image "file://${wallpapers.lockScreen}/$variant.png"; then
        fail "Both palettes are $variant, but Plasma could not refresh the workspace appearance."
      fi
    '';
  };
in
{
  home.packages = [ switcher ];

  systemd.user.services.plasma-catppuccin-reconcile = {
    Unit = {
      Description = "Match the NixOS palette to Catppuccin Plasma";
      ConditionEnvironment = "CATPPUCCIN_PLASMA=1";
      PartOf = [ "graphical-session.target" ];
      After = [ "plasma-workspace.target" ];
    };
    Service = {
      # Let the session finish starting while the system palette reconciles.
      Type = "exec";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe switcher} --reconcile";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
