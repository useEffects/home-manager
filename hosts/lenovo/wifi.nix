{ ... }:

let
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
}
