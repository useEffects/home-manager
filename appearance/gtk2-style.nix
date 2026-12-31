{
  lib,
  pkgs,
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
  design = import ./design.nix;
  inherit (design.appTab) radius;
  inset = design.hairline;
  slice = toString (radius + inset);
  size = toString (2 * (radius + inset) + 1);
  outline = toString design.hairline;
  inner = toString (inset + design.hairline / 2.0);
  innerBounds = toString (2 * radius + 1 - design.hairline);
  tabStrokes = {
    # GtkNotebook paints the current tab as NORMAL and the others as ACTIVE.
    NORMAL = colors.${accent};
    ACTIVE = colors.surface0;
  };
  tabSvg =
    state: stroke:
    pkgs.writeText "gtk2-tab-${state}.svg" ''
      <svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}">
        <rect x="${inner}" y="${inner}" width="${innerBounds}" height="${innerBounds}"
              rx="${toString (radius - design.hairline / 2.0)}"
              fill="${states.${state}.background}" stroke="${stroke}" stroke-width="${outline}"/>
      </svg>
    '';
  notebookRc = pkgs.writeText "gtk2-notebook.rc" ''
    style "catppuccin-notebook" = "catppuccin" {
      xthickness = ${toString design.space.xs}
      ythickness = ${toString design.space.xs}
      GtkNotebook::tab-curvature = ${toString design.space.xs}
      GtkNotebook::tab-overlap = 0
      engine "pixmap" {
        ${lib.concatMapStrings (state: ''
          image {
            function = EXTENSION
            detail = "tab"
            state = ${state}
            file = "${state}.png"
            border = { ${slice}, ${slice}, ${slice}, ${slice} }
            stretch = TRUE
          }
        '') (lib.attrNames tabStrokes)}
      }
    }
    class "GtkNotebook" style "catppuccin-notebook"
  '';
  tabs = pkgs.runCommandLocal "catppuccin-gtk2-tabs" { nativeBuildInputs = [ pkgs.librsvg ]; } (
    "install -Dm644 ${notebookRc} $out/gtkrc\n"
    + lib.concatStrings (
      lib.mapAttrsToList (
        state: stroke: "rsvg-convert ${tabSvg state stroke} -o $out/${state}.png\n"
      ) tabStrokes
    )
  );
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
  include "${tabs}/gtkrc"
''
