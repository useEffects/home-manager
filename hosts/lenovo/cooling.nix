{ pkgs, ... }:

let
  fanMode = "/sys/bus/platform/devices/VPC2004:00/fan_mode";
  coolingMode = "4";
  coolingStatus = pkgs.writeShellApplication {
    name = "lenovo-cooling-status";
    text = ''
      if ! read -r mode < ${fanMode}; then
        echo 'Lenovo firmware cooling mode is unavailable.' >&2
        exit 1
      fi
      printf 'Firmware fan mode: %s (configured: %s)\n' "$mode" ${coolingMode}
      status=0
      if [[ "$mode" != ${coolingMode} ]]; then
        echo 'The firmware has not retained the configured cooling mode.' >&2
        status=1
      fi

      for monitor in /sys/class/hwmon/hwmon*; do
        if [[ -r "$monitor/name" && $(<"$monitor/name") == coretemp &&
              -r "$monitor/temp1_input" ]]; then
          temperature=$(<"$monitor/temp1_input")
          if [[ "$temperature" =~ ^[0-9]+$ ]]; then
            printf 'CPU package: %d C\n' "$((temperature / 1000))"
            exit "$status"
          fi
        fi
      done
      echo 'CPU package temperature is unavailable.' >&2
      exit 1
    '';
  };
  setFanMode = ''
    setFanMode() {
      local mode=$1 attempt
      if [[ $(<${fanMode}) != "$mode" ]]; then
        printf '%s\n' "$mode" > ${fanMode}
      fi
      for (( attempt = 0; attempt < 5; attempt++ )); do
        if [[ $(<${fanMode}) == "$mode" ]]; then
          return 0
        fi
        ${pkgs.coreutils}/bin/sleep 0.2
      done
      echo "Lenovo firmware did not report fan mode $mode after setting it." >&2
      return 1
    }
  '';
in
{
  boot.kernelModules = [ "ideapad_laptop" ];
  environment.systemPackages = [ coolingStatus ];

  systemd.services.lenovo-cooling = {
    description = "Apply Lenovo firmware's Efficient Thermal Dissipation mode";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      RuntimeDirectory = "lenovo-cooling";
      RuntimeDirectoryMode = "0700";
    };
    script = ''
      set -euo pipefail
      if [[ $(</sys/class/dmi/id/sys_vendor) != LENOVO || $(</sys/class/dmi/id/product_name) != 83RR ]]; then
        echo 'This cooling preset only applies to the Lenovo IdeaPad Slim 3 15IWC11 (83RR).' >&2
        exit 1
      fi
      for (( attempt = 0; attempt < 20; attempt++ )); do
        [[ -r ${fanMode} ]] && break
        ${pkgs.coreutils}/bin/sleep 0.25
      done
      if [[ ! -r ${fanMode} ]]; then
        echo 'The IdeaPad driver did not expose firmware fan mode.' >&2
        exit 1
      fi
      previous=$(<${fanMode})
      case "$previous" in
        0|1|4) ;;
        *) echo "Unexpected Lenovo fan mode $previous; leaving it unchanged." >&2; exit 1 ;;
      esac
      printf '%s\n' "$previous" > "$RUNTIME_DIRECTORY/previous-mode"
      ${setFanMode}
      setFanMode ${coolingMode}
      echo "Lenovo firmware fan mode: $previous -> ${coolingMode}."
    '';
    postStop = ''
      set -euo pipefail
      if [[ -f "$RUNTIME_DIRECTORY/previous-mode" ]]; then
        previous=$(<"$RUNTIME_DIRECTORY/previous-mode")
        ${setFanMode}
        setFanMode "$previous"
        echo "Restored Lenovo firmware fan mode $previous."
      fi
    '';
  };
}
