{
  lib,
  colors,
  accent,
  accentForeground,
}:

let
  states = {
    NORMAL = {
      foreground = colors.text;
      background = colors.base;
    };
    ACTIVE = {
      foreground = colors.text;
      background = colors.surface1;
    };
    PRELIGHT = {
      foreground = colors.text;
      background = colors.surface0;
    };
    SELECTED = {
      foreground = accentForeground;
      background = colors.${accent};
    };
    INSENSITIVE = {
      foreground = colors.overlay0;
      background = colors.base;
    };
  };
in
''
  style "catppuccin" {
    ${lib.concatStrings (
      lib.mapAttrsToList (state: scheme: ''
        fg[${state}] = "${scheme.foreground}"
        text[${state}] = "${scheme.foreground}"
        bg[${state}] = "${scheme.background}"
        base[${state}] = "${scheme.background}"
      '') states
    )}
  }
  class "GtkWidget" style "catppuccin"
''
