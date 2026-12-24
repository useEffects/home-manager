{
  config,
  lib,
  pkgs,
  ...
}:

let
  upstream = pkgs.fetchFromGitHub {
    owner = "dfrico";
    repo = "catppuccin-ranger";
    rev = "223f3e660679edfa7b5c8eddfe89402c09250b17";
    hash = "sha256-KLUyGSf61+mTMOzjYS0+OLwZNVOXpDQ5ucCOdPpWhXU=";
  };
  themes = pkgs.runCommandLocal "catppuccin-ranger" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    cp ${upstream}/*.py .
    python build.py
    mv output "$out"
  '';
  theme = "catppuccin_${config.catppuccin.flavor}";
  previewTools = with pkgs; [
    _7zz
    bat
    catdoc
    chafa
    ffmpegthumbnailer
    file
    imagemagick
    jq
    libarchive
    librsvg
    mediainfo
    odt2txt
    poppler-utils
    python3Packages.docx2txt
    python3Packages.xlsx2csv
    unrar
    w3m
  ];
  preview = pkgs.writeShellScript "ranger-preview" ''
    export PATH=${lib.makeBinPath previewTools}:$PATH
    images=$5

    case "''${1,,}" in
      *.docx) docx2txt "$1" && exit 5;;
    esac

    thumbnail() {
      case "$mime" in
        application/pdf)
          pdftoppm -f 1 -l 1 -singlefile -scale-to 1400 -png -- "$1" > "$2";;
        video/*)
          ffmpegthumbnailer -i "$1" -o "$2" -s 960 -c png;;
        image/avif|image/heic|image/heif|image/jxl)
          magick -- "$1[0]" -auto-orient -thumbnail 1400x1400 "png:$2";;
      esac
    }

    if [[ "$images" == True ]]; then
      mime=$(file --dereference --brief --mime-type -- "$1")
      if [[ -n "''${KITTY_WINDOW_ID:-}" || "''${TERM:-}" == xterm-kitty ]]; then
        case "$mime" in
          application/pdf|video/*|image/avif|image/heic|image/heif|image/jxl)
            temp=$(mktemp -- "$4.XXXXXX") || exit 1
            if thumbnail "$1" "$temp" && mv -- "$temp" "$4"; then
              exit 6
            fi
            rm -f -- "$temp"
            ;;
        esac
      else
        if [[ "$mime" == image/* ]] && chafa --format symbols --animate off --size "$2"x"$3" -- "$1"; then
          exit 0
        fi
        images=False
      fi
    fi

    exec ${pkgs.ranger}/share/doc/ranger/config/scope.sh "$1" "$2" "$3" "$4" "$images"
  '';
in
{
  programs.ranger = {
    enable = true;
    settings = {
      colorscheme = theme;
      preview_images = true;
      preview_images_method = "kitty";
      preview_script = toString preview;
    };
  };
  xdg.configFile."ranger/colorschemes/${theme}.py".source = "${themes}/${theme}.py";
}
