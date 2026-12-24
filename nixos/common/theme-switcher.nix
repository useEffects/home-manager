{
  config,
  lib,
  pkgs,
  ...
}:

let
  readlink = lib.getExe' pkgs.coreutils "readlink";
  switchTheme = pkgs.writeShellScript "switch-system-catppuccin" ''
    set -euo pipefail

    exec 9>/run/catppuccin-theme/switch.lock
    ${lib.getExe' pkgs.util-linux "flock"} 9

    # Only use the prebuilt targets from the administrator's NixOS profile.
    if ! base=$(${readlink} -e /nix/var/nix/profiles/system) ||
       ! latte=$(${readlink} -e "$base/specialisation/latte") ||
       ! current=$(${readlink} -e /run/current-system); then
      echo "The active NixOS profile has no Catppuccin specialisation." >&2
      exit 1
    fi

    if [[ "$current" != "$base" && "$current" != "$latte" ]]; then
      echo "Activate the selected NixOS generation before switching themes." >&2
      exit 1
    fi

    case "''${1:-}" in
      mocha) target="$base" ;;
      latte) target="$latte" ;;
      *) echo "Invalid Catppuccin system variant." >&2; exit 1 ;;
    esac

    if [[ "$target" != "$current" ]]; then
      exec "$target/bin/switch-to-configuration" test
    fi
  '';
in
{
  specialisation.latte.configuration.catppuccin.flavor = "latte";

  environment.etc."catppuccin/flavor".text = "${config.catppuccin.flavor}\n";

  systemd.services."catppuccin-theme@" = {
    description = "Activate the prebuilt Catppuccin %i system appearance";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${switchTheme} %i";
      RuntimeDirectory = "catppuccin-theme";
      RuntimeDirectoryMode = "0700";
      RuntimeDirectoryPreserve = "yes";
    };
  };

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id !== "org.freedesktop.systemd1.manage-units" ||
          action.lookup("verb") !== "start" || !subject.isInGroup("wheel"))
        return;

      const unit = action.lookup("unit");
      if (unit === "catppuccin-theme@mocha.service" || unit === "catppuccin-theme@latte.service")
        return polkit.Result.YES;
    });
  '';
}
