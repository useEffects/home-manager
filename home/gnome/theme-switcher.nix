{
  config,
  lib,
  pkgs,
  ...
}:

let
  state = "${config.xdg.stateHome}/home-manager";
  profile = "${config.xdg.stateHome}/nix/profiles/home-manager";
  legacyProfile = "/nix/var/nix/profiles/per-user/${config.home.username}/home-manager";
  watcher = pkgs.writeShellScript "watch-gnome-catppuccin" ''
    set -euo pipefail
    state=${lib.escapeShellArg state}
    key=/org/gnome/desktop/interface/color-scheme
    dconf=${lib.getExe pkgs.dconf}
    cat=${lib.getExe' pkgs.coreutils "cat"}
    systemFlavor=/run/current-system/etc/catppuccin/flavor

    switch_system() {
      ${lib.getExe' pkgs.systemd "systemctl"} --system --no-ask-password start "catppuccin-theme@$1.service" &&
        [ "$("$cat" "$systemFlavor")" = "$1" ]
    }

    switch_theme() {
      local preference current desired base generation message systemCurrent=""
      preference=$("$dconf" read "$key")
      current=$("$cat" "$state/theme-flavor")
      case "$preference" in
        "'prefer-dark'"|"") desired=mocha ;;
        "'prefer-light'"|"'default'") desired=latte ;;
        *) printf 'Unsupported GNOME color scheme: %s\n' "$preference" >&2; return 1 ;;
      esac
      if [ -r "$systemFlavor" ]; then
        systemCurrent=$("$cat" "$systemFlavor")
      fi
      if [ "$desired" = "$current" ] && { [ -z "$systemCurrent" ] || [ "$desired" = "$systemCurrent" ]; }; then
        return
      fi

      base=${lib.escapeShellArg profile}
      if [ ! -e "$base/gen-version" ]; then
        base=${lib.escapeShellArg legacyProfile}
      fi
      generation="$base"
      if [ "$desired" = latte ]; then
        generation="$base/specialisation/latte"
      fi
      # Use the same activation driver as home-manager switch --specialisation,
      # keeping the existing base profile and its rollback history intact.
      if [ ! -e "$base/gen-version" ] || [ ! -x "$generation/activate" ]; then
        message="The current Home Manager generation does not include the $desired configuration."
      elif [ -n "$systemCurrent" ] && [ "$desired" != "$systemCurrent" ] && ! switch_system "$desired"; then
        message="Could not activate the cached $desired NixOS specialisation."
      elif [ "$desired" = "$current" ] ||
           NIX_CONFIG='extra-experimental-features = nix-command flakes' "$generation/activate" --driver-version 1; then
        return
      else
        message="Could not activate the cached $desired Home Manager configuration."
      fi

      if [ -n "$systemCurrent" ] && [ "$("$cat" "$systemFlavor")" != "$systemCurrent" ] &&
         ! switch_system "$systemCurrent"; then
        printf 'Could not restore the previous NixOS theme.\n' >&2
      fi

      printf '%s\n' "$message" >&2
      if ! ${lib.getExe' pkgs.libnotify "notify-send"} "Catppuccin" "$message"; then
        printf 'Could not show the Catppuccin desktop notification.\n' >&2
      fi
      if [ "$current" = mocha ]; then
        "$dconf" write "$key" "'prefer-dark'"
      else
        "$dconf" write "$key" "'prefer-light'"
      fi
    }

    "$dconf" watch "$key" | {
      switch_theme
      while IFS= read -r line; do
        if [ "$line" = "$key" ]; then
          switch_theme
        fi
      done
    }
  '';
in
{
  specialisation.latte.configuration.catppuccin.flavor = "latte";
  xdg.stateFile."home-manager/theme-flavor".text = "${config.catppuccin.flavor}\n";

  systemd.user.services.catppuccin-theme-switcher = {
    Unit = {
      Description = "Switch Catppuccin user and system specialisations from GNOME Dark Style";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${watcher}";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
