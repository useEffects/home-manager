{ lib, pkgs, ... }:

let
  version = "1.0.34.624";
  installer = pkgs.fetchurl {
    name = "albion-online-setup";
    url = "https://live.albiononline.com/clients/20261209144422/albion-online-setup";
    hash = "sha256-tziX8mZ+XCDtWS5jb5kChP0KZJ4w2VVCt9XkNIsdEic=";
  };
  payload =
    pkgs.runCommand "albion-online-launcher-${version}"
      {
        nativeBuildInputs = [
          pkgs.libarchive
          pkgs.imagemagick
        ];
      }
      ''
        bsdtar -xf ${installer} data
        test "$(tr -d '\r\n' < data/launcher/version.txt)" = launcher-linux-full-${version}
        chmod +x data/launcher/{Albion-Online,QtWebEngineProcess}
        magick data/AlbionOnline.xpm data/AlbionOnline.png
        mv data "$out"
      '';
  launch = pkgs.writeShellScript "launch-albion-online" ''
    set -euo pipefail

    installDir="$HOME/albiononline"
    launcher="$installDir/launcher"
    if [[ ! -x "$launcher/Albion-Online" ]]; then
      if [[ -e "$installDir" || -L "$installDir" ]]; then
        printf 'Albion Online: existing installation is missing its launcher: %s\n' "$installDir" >&2
        exit 1
      fi

      # The launcher updates itself and the game beside it, outside the Nix store.
      staging=$(mktemp -d -- "$HOME/.albiononline.XXXXXXXX")
      trap 'rm -r -- "$staging"' EXIT
      cp -R -- ${payload}/. "$staging"
      chmod -R u+rwX -- "$staging"
      mv -T --update=none-fail -- "$staging" "$installDir"
      trap - EXIT
    fi

    cd -- "$launcher"
    export LD_LIBRARY_PATH="$PWD''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export QT_PLUGIN_PATH="$PWD/plugins"
    export QT_QPA_PLATFORM=xcb
    exec ./Albion-Online "$@"
  '';
  albion = pkgs.buildFHSEnv {
    pname = "albion-online";
    inherit version;
    runScript = toString launch;
    targetPkgs =
      p: with p; [
        alsa-lib
        e2fsprogs
        expat
        fontconfig
        glib
        libdrm
        libgbm
        libglvnd
        libgpg-error
        libpulseaudio
        libx11
        libxcb
        libxcursor
        libxext
        libxi
        libxrandr
        libxrender
        mesa
        procps
        sqlite.out
        zlib
      ];
  };
in
{
  home.packages = [ albion ];
  xdg.desktopEntries.albion-online = {
    name = "Albion Online";
    exec = lib.getExe' albion "albion-online";
    icon = "${payload}/AlbionOnline.png";
    categories = [
      "Game"
      "RolePlaying"
    ];
    terminal = false;
    settings.StartupWMClass = "Albion-Online";
  };
}
