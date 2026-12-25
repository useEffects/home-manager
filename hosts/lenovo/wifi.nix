{ pkgs, ... }:

let
  sleepTargets = [
    "suspend.target"
    "hibernate.target"
    "hybrid-sleep.target"
    "suspend-then-hibernate.target"
  ];
  # MediaTek MT7920 Wi-Fi card and the Intel PCIe root port it sits behind.
  card = ''ATTR{vendor}=="0x14c3", ATTR{device}=="0x7920"'';
  rootPort = ''ATTR{vendor}=="0x8086", ATTR{device}=="0x4d61"'';
  stayPowered = ''ATTR{d3cold_allowed}="0", ATTR{power/control}="on"'';
in
{
  boot.extraModprobeConfig = ''
    options mt7921e disable_aspm=1
  '';

  # The card fails to come back once its slot is powered off (D3cold).
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="pci", ${card}, ${stayPowered}
    ACTION=="add", SUBSYSTEM=="pci", ${rootPort}, ${stayPowered}
  '';

  # If the driver still fails to probe, reset the slot and rescan instead of
  # needing a full power drain.
  systemd.services.lenovo-wifi-recover = {
    description = "Recover the Lenovo MT7920 Wi-Fi card if its driver failed to load";
    wantedBy = [ "multi-user.target" ] ++ sleepTargets;
    after = [
      "systemd-udev-settle.service"
      "systemd-modules-load.service"
    ] ++ sleepTargets;
    serviceConfig.Type = "oneshot";
    path = [
      pkgs.coreutils
      pkgs.systemd
    ];
    script = ''
      set -uo pipefail
      findCard() {
        local device
        for device in /sys/bus/pci/devices/*; do
          if [[ $(<"$device/vendor") == 0x14c3 && $(<"$device/device") == 0x7920 ]]; then
            echo "$device"
            return 0
          fi
        done
        return 1
      }

      udevadm settle --timeout=10
      card=$(findCard) || card=
      if [[ -n "$card" && -e "$card/driver" ]]; then
        exit 0
      fi
      if [[ -z "$card" ]]; then
        echo 'Wi-Fi card is missing from the PCI bus; rescanning.' >&2
        echo 1 > /sys/bus/pci/rescan
        udevadm settle --timeout=10
        card=$(findCard) || card=
        [[ -n "$card" && -e "$card/driver" ]] && exit 0
        if [[ -z "$card" ]]; then
          echo 'Wi-Fi card did not reappear; a full power drain is needed.' >&2
          exit 1
        fi
      fi

      port=$(dirname "$(readlink -f "$card")")
      for attempt in 1 2 3; do
        echo "mt7921e is not bound; resetting the Wi-Fi slot (attempt $attempt)." >&2
        card=$(findCard) || card=
        if [[ -n "$card" ]]; then
          echo 1 > "$port/reset_subordinate" 2>/dev/null || true
          echo 1 > "$card/remove"
        fi
        echo 1 > "$port/reset" 2>/dev/null || true
        sleep 1
        echo 1 > /sys/bus/pci/rescan
        udevadm settle --timeout=10
        card=$(findCard) || card=
        if [[ -n "$card" && -e "$card/driver" ]]; then
          echo 'Wi-Fi card recovered.'
          exit 0
        fi
        sleep 2
      done
      echo 'Wi-Fi card is still inaccessible; shut down and drain power.' >&2
      exit 1
    '';
  };
}
