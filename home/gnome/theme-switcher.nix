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

    switch_theme() {
      local preference current desired base generation message
      preference=$("$dconf" read "$key")
      current=$(${lib.getExe' pkgs.coreutils "cat"} "$state/theme-flavor")
      case "$preference" in
        "'prefer-dark'"|"") desired=mocha ;;
        "'prefer-light'"|"'default'") desired=latte ;;
        *) printf 'Unsupported GNOME color scheme: %s\n' "$preference" >&2; return 1 ;;
      esac
      if [ "$desired" = "$current" ]; then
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
      if [ -e "$base/gen-version" ] && [ -x "$generation/activate" ]; then
        if NIX_CONFIG='extra-experimental-features = nix-command flakes' "$generation/activate" --driver-version 1; then
          return
        fi
        message="Could not activate the cached $desired configuration."
      else
        message="The current Home Manager generation does not include the $desired configuration."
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

    "$dconf" watch "$key" | while IFS= read -r line; do
      if [ "$line" = "$key" ]; then
        switch_theme
      fi
    done
  '';
in
{
  specialisation.latte.configuration.catppuccin.flavor = "latte";
  xdg.stateFile."home-manager/theme-flavor".text = "${config.catppuccin.flavor}\n";

  systemd.user.services.catppuccin-theme-switcher = {
    Unit = {
      Description = "Switch Catppuccin Home Manager specialisations from GNOME Dark Style";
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
