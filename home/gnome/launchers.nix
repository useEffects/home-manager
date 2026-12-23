{
  config,
  lib,
  pkgs,
  ...
}:

let
  apps = "${config.xdg.dataHome}/applications";
  firefox = lib.getExe config.programs.firefox.finalPackage;
  console = lib.getExe' pkgs.gnome-console "kgx";
  entries = pkgs.runCommandLocal "gnome-profile-launchers" { } ''
    mkdir -p "$out"
    for entry in ${config.home.path}/share/applications/*.desktop; do
      [ -f "$entry" ] || continue
      name=$(basename "$entry")
      case "$name" in
        firefox.desktop)
          substitute "$entry" "$out/$name" --replace-fail 'Exec=firefox ' 'Exec=${firefox} '
          ;;
        kitty.desktop)
          substitute "$entry" "$out/$name" \
            --replace-fail $'\nName=kitty\n' $'\nName=Kitty Terminal\nKeywords=terminal;shell;command line;\n'
          ;;
        org.gnome.Console.desktop)
          substitute "$entry" "$out/$name" \
            --replace-fail 'Exec=kgx' 'Exec=${console}' \
            --replace-fail 'DBusActivatable=true' 'DBusActivatable=false'
          sed -i -E '/^Keywords(\[[^]]+\])?=/s/(^|[=;])[Tt]erminal;/\1/g' "$out/$name"
          ;;
        *)
          ln -s "$entry" "$out/$name"
          ;;
      esac
    done
  '';
in
{
  home.packages = [ pkgs.gnome-console ];

  dconf.settings."org/gnome/shell".favorite-apps = [
    "code.desktop"
    "kitty.desktop"
    "firefox.desktop"
    "github-copilot-desktop.desktop"
    "org.gnome.Nautilus.desktop"
  ];

  xdg.dataFile.applications = {
    source = entries;
    recursive = true;
  };

  home.activation.refreshDesktopEntries =
    lib.hm.dag.entryAfter [ "linkGeneration" "installPackages" ]
      ''
        run mkdir -p -- ${lib.escapeShellArg apps}
        run ${lib.getExe' config.xdg.mime.desktopFileUtilsPackage "update-desktop-database"} ${lib.escapeShellArg apps}
      '';
}
