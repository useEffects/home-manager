# Colours for Firefox's own pages: New Tab, Settings, Add-ons and their dialogs.
# The Catppuccin add-on themes the window but can't reach these. Firefox derives
# hundreds of tokens from the ones below, so only the sources are set.
{
  lib,
  palette,
  accent,
  variants,
}:

let
  ink = palette.mocha.colors.crust.hex;
  tokens =
    variant:
    let
      p = lib.mapAttrs (_: color: color.hex) palette.${variant}.colors;
      onto =
        color: amount: base:
        "color-mix(in srgb, ${color} ${toString amount}%, ${base})";
      pointed = color: onto p.text 12 color;
      pressed = color: onto p.text 22 color;
      tint = color: onto color 20 p.base;
    in
    {
      background-color-canvas = p.base;
      background-color-box = p.surface0;
      background-color-box-info = p.surface0;
      background-color-critical = tint p.red;
      background-color-information = tint p.blue;
      background-color-success = tint p.green;
      background-color-warning = tint p.yellow;
      panel-background-color = p.surface0;
      input-background-color = p.surface0;
      table-background-color = p.base;
      table-row-background-color-alternate = p.mantle;
      newtab-weather-background-color = p.surface0;
      newtab-background-card = p.surface0;

      text-color = p.text;
      text-color-deemphasized = p.subtext0;
      text-color-error = p.red;
      panel-text-color = p.text;
      icon-color = p.subtext1;
      icon-color-critical = p.red;
      icon-color-information = p.blue;
      icon-color-success = p.green;
      icon-color-warning = p.yellow;
      link-color = p.blue;
      newtab-wordmark-color = p.text;

      color-accent-primary = p.${accent};
      color-accent-primary-hover = pointed p.${accent};
      color-accent-primary-active = pressed p.${accent};
      color-accent-primary-selected = p.${accent};
      color-accent-attention = p.green;
      text-color-accent-primary-selected = ink;
      button-text-color-primary = ink;
      newtab-primary-element-text-color = ink;
      table-header-text-color = ink;

      button-text-color = p.text;
      button-background-color = p.surface1;
      button-background-color-hover = p.surface2;
      button-background-color-active = pressed p.surface2;
      button-background-color-ghost = "transparent";
      button-background-color-ghost-hover = p.surface1;
      button-background-color-ghost-active = p.surface2;
      button-background-color-muted = p.surface1;
      button-background-color-muted-hover = p.surface2;
      button-background-color-muted-active = pressed p.surface2;
      button-border-color = "transparent";
      card-header-background-color = "transparent";
      button-background-color-destructive = p.red;
      button-background-color-destructive-hover = pointed p.red;
      button-background-color-destructive-active = pressed p.red;
      button-text-color-destructive = if variant == variants.light then p.base else ink;

      # Flat: tone separates surfaces, so only controls keep an outline.
      border-color = p.surface1;
      border-color-interactive = p.overlay0;
      popup-border-color = "transparent";
      card-border-color = "transparent";
      box-shadow-color-darker-layer-1 = "transparent";
      box-shadow-color-darker-layer-2 = "transparent";
      box-shadow-color-lighter-layer-1 = "transparent";
      box-shadow-color-lighter-layer-2 = "transparent";
    };
  # light-dark() follows each page's own scheme, as Firefox's defaults do.
  pairs = lib.zipAttrsWith (_: colors: "light-dark(${lib.concatStringsSep ", " colors})") [
    (tokens variants.light)
    (tokens variants.dark)
  ];
in
''
  @-moz-document url-prefix("about:") {
    @media (forced-colors: none) {
      :root {
  ${lib.concatStrings (
    lib.mapAttrsToList (name: value: "      --${name}: ${value} !important;\n") pairs
  )}
      }
      dialog { color: var(--text-color) !important; }
    }
  }
''
