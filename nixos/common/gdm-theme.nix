{
  pkgs,
  palette,
  flavor,
  accent,
}:

pkgs.runCommand "gnome-greeter-catppuccin"
  {
    nativeBuildInputs = [
      pkgs.glib.dev
      pkgs.jq
    ];
  }
  ''
    data=${pkgs.gnome-shell}/share/gnome-shell
    resource=$data/gnome-shell-theme.gresource
    stylesheet=/org/gnome/shell/theme/gnome-shell-${if flavor == "latte" then "light" else "dark"}.css

    mkdir -p "$out/share/gnome-shell" resources
    for entry in "$data"/*; do
      if [ "$entry" != "$resource" ]; then
        ln -s "$entry" "$out/share/gnome-shell/"
      fi
    done

    printf '<gresources><gresource prefix="/">\n' > theme.xml
    gresource list "$resource" | while IFS= read -r entry; do
      relative="''${entry#/}"
      mkdir -p "resources/$(dirname "$relative")"
      gresource extract "$resource" "$entry" > "resources/$relative"
      printf '<file>%s</file>\n' "$relative" >> theme.xml
    done
    printf '</gresource></gresources>\n' >> theme.xml
    test -s "resources$stylesheet"

    base=$(jq -er '.${flavor}.colors.base.hex' ${palette}/palette.json)
    frame=$(jq -er '.${flavor}.colors.crust.hex' ${palette}/palette.json)
    text=$(jq -er '.${flavor}.colors.text.hex' ${palette}/palette.json)
    highlight=$(jq -er '.${flavor}.colors.${accent}.hex' ${palette}/palette.json)
    cat >> "resources$stylesheet" <<EOF

    #lockDialogGroup { background-color: $base; }
    #panel.login-screen { background-color: $frame; color: $text; }
    .login-dialog { color: $text; }
    .login-dialog .login-dialog-user-list-item:selected { border-color: $highlight; }
    EOF

    glib-compile-resources theme.xml --sourcedir=resources \
      --target="$out/share/gnome-shell/gnome-shell-theme.gresource"
  ''
