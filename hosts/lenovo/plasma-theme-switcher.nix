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
in
{
  systemd.user.services.catppuccin-theme-switcher.Unit.ConditionEnvironment =
    "!XDG_CURRENT_DESKTOP=KDE";

  home.packages = [
    (pkgs.writeShellApplication {
      name = "plasma-catppuccin";
      text = ''
        case ":''${XDG_CURRENT_DESKTOP:-}:" in
          *:KDE:*) ;;
          *) printf 'Run this command in the Plasma session.\n' >&2; exit 1 ;;
        esac
        profile=${lib.escapeShellArg "${config.xdg.stateHome}/nix/profiles/home-manager"}
        legacyProfile=${lib.escapeShellArg "/nix/var/nix/profiles/per-user/${config.home.username}/home-manager"}
        if [[ ! -e "$profile/gen-version" ]]; then
          profile="$legacyProfile"
        fi
        state=${lib.escapeShellArg "${config.xdg.stateHome}/home-manager/theme-flavor"}
        case "''${1:-}" in
          mocha) variant=mocha; generation="$profile" ;;
          latte) variant=latte; generation="$profile/specialisation/latte" ;;
          *) printf 'Usage: plasma-catppuccin mocha|latte\n' >&2; exit 2 ;;
        esac
        if [[ ! -x "$generation/activate" || ! -r "$state" ]]; then
          printf 'The active Home Manager profile does not contain the %s palette.\n' "$variant" >&2
          exit 1
        fi
        if [[ "$(<"$state")" != "$variant" ]]; then
          "$generation/activate" --driver-version 1
        fi
        kvantummanager --set "catppuccin-$variant-${config.catppuccin.accent}"
        plasma-apply-lookandfeel --apply "org.useeffects.catppuccin.$variant"
        plasma-apply-wallpaperimage "${wallpapers.desktop}/$variant.png"
        kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
        kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper \
          --group org.kde.image --group General --key Image "file://${wallpapers.lockScreen}/$variant.png"
      '';
    })
  ];
}
