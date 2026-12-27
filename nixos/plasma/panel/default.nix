{
  pkgs,
  lib,
  palette,
}:

let
  k = pkgs.kdePackages;
  pulse = pkgs.pulseaudio;
  readings = pkgs.runCommand "plasma-status-readings" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    mkdir -p "$out/bin" "$out/lib"
    substitute ${./readings.mjs} "$out/lib/readings.mjs" \
      --replace-fail '@pactl@' '${lib.getExe' pulse "pactl"}' \
      --replace-fail '@parec@' '${lib.getExe' pulse "parec"}'
    cp ${../../..}/home/gnome/panel-theme/audio-spectrum.js "$out/lib/audio-spectrum.js"
    cp ${../../..}/home/gnome/download-meter/rate.js "$out/lib/download-rate.js"
    cp ${./metrics.mjs} "$out/lib/metrics.mjs"
    makeWrapper ${lib.getExe pkgs.gjs} "$out/bin/plasma-status-readings" \
      --add-flags "-m $out/lib/readings.mjs" --set LC_ALL C \
      --prefix GI_TYPELIB_PATH : ${lib.makeSearchPath "lib/girepository-1.0" [ pkgs.networkmanager ]}
  '';
  appearanceJs = pkgs.writeText "plasma-status-appearance.js" (
    ''
      .pragma library
      const typography = ${builtins.toJSON (import ../../../appearance/font-settings.nix)};
    ''
    +
      lib.concatMapStrings
        (variant: ''
          const ${variant} = ${
            builtins.toJSON (lib.mapAttrs (_: value: value.hex) palette.${variant}.colors)
          };
        '')
        [
          "latte"
          "mocha"
        ]
  );
in
pkgs.stdenv.mkDerivation {
  pname = "catppuccin-plasma-status";
  version = "1";
  src = ./.;
  nativeBuildInputs = [ pkgs.cmake ];
  buildInputs = [
    k.qtbase
    k.qtdeclarative
  ];
  dontWrapQtApps = true;
  cmakeFlags = [ "-DPANEL_READINGS=${lib.getExe' readings "plasma-status-readings"}" ];
  postInstall = ''
    applet="$out/share/plasma/plasmoids/org.useeffects.catppuccin.status"
    cp "$src/metadata.json" "$applet/"
    install -Dm644 "$src/config.xml" "$applet/contents/config/main.xml"
    cp "$src/"*.qml "$applet/contents/ui/"
    printf 'singleton Design 1.0 Design.qml\nsingleton NotificationFocus 1.0 NotificationFocus.qml\n' \
      > "$applet/contents/ui/qmldir"
    cp ${appearanceJs} "$applet/contents/ui/appearance.js"
    printf 'plugin panelstream\n' > "$applet/contents/ui/stream/qmldir"
  '';
}
