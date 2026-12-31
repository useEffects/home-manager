{
  pkgs,
  lib,
  palette,
  accent,
}:

let
  k = pkgs.kdePackages;
  pulse = pkgs.pulseaudio;
  whiteSurApps = "${pkgs.whitesur-icon-theme}/share/icons/WhiteSur/apps/scalable";
  artwork = {
    code = "visual-studio-code";
    "com.discordapp.Discord" = "com.discordapp.Discord";
    "com.slack.Slack" = "com.slack.Slack";
    "com.spotify.Client" = "com.spotify.Client";
    discord = "com.discordapp.Discord";
    firefox = "firefox";
    "github-copilot-desktop" = "copilot";
    kitty = "kitty";
    "org.kde.dolphin" = "org.kde.dolphin";
    "org.telegram.desktop" = "org.telegram.desktop";
    slack = "com.slack.Slack";
    spotify = "com.spotify.Client";
    telegram = "org.telegram.desktop";
  };
  appArtwork = pkgs.writeText "AppArtwork.js" (
    ".pragma library\nconst byId = "
    + builtins.toJSON (lib.mapAttrs (_: icon: "file://${whiteSurApps}/${icon}.svg") artwork)
    + ";\n"
    + builtins.readFile ../app-artwork.js
  );
  readings = pkgs.runCommand "plasma-status-readings" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    mkdir -p "$out/bin" "$out/lib"
    substitute ${./readings.mjs} "$out/lib/readings.mjs" \
      --replace-fail '@pactl@' '${lib.getExe' pulse "pactl"}' \
      --replace-fail '@parec@' '${lib.getExe' pulse "parec"}'
    cp ${../../../home/gnome/panel-theme/audio-spectrum.js} "$out/lib/audio-spectrum.js"
    cp ${../../../home/gnome/download-meter/rate.js} "$out/lib/download-rate.js"
    cp ${./metrics.mjs} "$out/lib/metrics.mjs"
    makeWrapper ${lib.getExe pkgs.gjs} "$out/bin/plasma-status-readings" \
      --add-flags "-m $out/lib/readings.mjs" --set LC_ALL C \
      --prefix GI_TYPELIB_PATH : ${lib.makeSearchPath "lib/girepository-1.0" [ pkgs.networkmanager ]}
  '';
  tokens = pkgs.writeText "plasma-panel-tokens.js" (
    ".pragma library\n"
    + lib.concatStrings (
      lib.mapAttrsToList (name: value: "const ${name} = ${builtins.toJSON value};\n") {
        inherit accent;
        design = import ../../../appearance/design.nix;
        inherit (import ../../../appearance/font-settings.nix) sans;
        palettes = lib.mapAttrs (_: variant: lib.mapAttrs (_: value: value.hex) variant.colors) {
          inherit (palette) latte mocha;
        };
      }
    )
  );
  tabboxId = (lib.importJSON ../overview/tabbox.json).KPlugin.Id;
  tabbox = pkgs.applyPatches {
    name = tabboxId;
    src = "${k.kwin}/share/kwin/tabbox/thumbnail_grid";
    patches = [ ../overview/thumbnail-grid.patch ];
  };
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
    for singleton in Design NotificationFocus StatusIcons; do
      printf 'singleton %s 1.0 %s.qml\n' "$singleton" "$singleton"
    done > "$applet/contents/ui/qmldir"
    cp ${tokens} "$applet/contents/ui/tokens.js"
    for icon in ${lib.escapeShellArgs (lib.unique (lib.attrValues artwork))}; do
      test -s "${whiteSurApps}/$icon.svg"
    done
    cp ${appArtwork} "$applet/contents/ui/AppArtwork.js"
    printf 'plugin panelstream\n' > "$applet/contents/ui/stream/qmldir"

    # The launcher is the same widget under a second name that Plasma's Super key finds.
    launcher="$out/share/plasma/plasmoids/org.useeffects.catppuccin.launcher"
    mkdir -p "$launcher"
    install -m644 "$src/launcher.json" "$launcher/metadata.json"
    cp -r "$applet/contents" "$launcher/"

    # KWin runs the overview, which shares the panel's design.
    overview="$out/share/kwin/effects/catppuccin-overview"
    mkdir -p "$overview/contents/ui"
    cp ${../overview}/metadata.json "$overview/"
    cp ${../overview}/*.qml "$src/"{Design,FlatButton,PanelIcon,RoundButton}.qml "$overview/contents/ui/"
    cp ${tokens} "$overview/contents/ui/tokens.js"
    printf 'singleton Design 1.0 Design.qml\n' > "$overview/contents/ui/qmldir"

    # Keep KWin's stock grid behavior, with the same preview frame as Overview.
    switcher="$out/share/kwin/tabbox/${tabboxId}"
    install -Dm644 ${tabbox}/contents/ui/main.qml "$switcher/contents/ui/main.qml"
    cp ${../overview/tabbox.json} "$switcher/metadata.json"
    cp "$overview/contents/ui/"{Design.qml,PreviewFrame.qml,tokens.js,qmldir} "$switcher/contents/ui/"

    # KDE takes the lock screen and power menu from a shell package. This one holds
    # only those two, and Plasma falls back to its own for the rest.
    shell="$out/share/plasma/shells/org.useeffects.catppuccin.desktop"
    mkdir -p "$shell/contents/"{lockscreen,logout}
    cp ${../../session}/shell.json "$shell/metadata.json"
    cp ${../../session}/Logout.qml "$src/"{Design,FlatButton,PanelIcon}.qml "$shell/contents/logout/"
    cp ${../../session}/{LockScreen,LockExtras,Unlock}.qml \
      "$src/"{Battery,Design,FlatButton,Level,MediaRow,NowPlaying,OsdItem,PanelIcon,RoundButton,StatusIcons}.qml \
      "$shell/contents/lockscreen/"
    for part in lockscreen logout; do
      cp ${tokens} "$shell/contents/$part/tokens.js"
      printf 'singleton Design 1.0 Design.qml\n' > "$shell/contents/$part/qmldir"
    done
    printf 'singleton %s 1.0 %s.qml\n' StatusIcons StatusIcons Unlock Unlock >> "$shell/contents/lockscreen/qmldir"
    # Unlock.qml relies on these. If KDE renames one, stop here rather than at a locked screen.
    for name in startAuthenticating stopAuthenticating respond promptForSecretChanged \
      loginFailedDelayStarted failed succeeded; do
      strings ${k.kscreenlocker}/libexec/.kscreenlocker_greet-wrapped | grep -qx "$name" ||
        { echo "KDE's lock screen no longer has $name; update desktop/session/Unlock.qml"; exit 1; }
    done

    # Plasma finds its overlay by module name, so a module of that name replaces it.
    overlay="$out/lib/qml/org/kde/plasma/workspace/osd"
    mkdir -p "$overlay"
    for part in Osd OsdItem Level PanelIcon Design StatusIcons; do
      ln -s "$applet/contents/ui/$part.qml" "$overlay/"
    done
    ln -s "$applet/contents/ui/tokens.js" "$overlay/"
    printf '%s\n' 'module org.kde.plasma.workspace.osd' 'singleton Design 1.0 Design.qml' \
      'singleton StatusIcons 1.0 StatusIcons.qml' 'Osd 1.0 Osd.qml' 'OsdItem 1.0 OsdItem.qml' > "$overlay/qmldir"
  '';
}
