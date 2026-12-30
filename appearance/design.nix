# Design tokens for the Plasma desktop. The shell theme, window frames, widgets and
# panel all read these values, so a change here restyles every surface at once.
#
# The language is flat and compact: solid fills and subtle hairlines, with no
# shadows or translucency.
rec {
  # Point sizes that land on whole pixels at 96 DPI: 11, 12, 13, 14, 20 and 56 px.
  text = {
    caption = 8;
    body = 9;
    label = 10;
    title = 10.5;
    display = 15;
    clock = 42;
  };

  space = {
    xs = 4;
    sm = 6;
    md = 8;
    lg = 12;
  };

  # Material's shape scale. Nested corners are concentric: a tile follows the
  # popover around it, and Klassy adds a menu's margin to the item inside.
  radius = {
    bar = 2;
    meter = 4;
    control = 9;
    dock = radius.control + space.sm;
    window = 0;
    tile = popover.radius - popover.padding;
  };

  hairline = 1;

  popover = {
    radius = 28;
    padding = 12;
  };

  size = {
    tile = 44;
    level = 32;
    button = 30;
    day = 26;
  };

  # Icons in the bar are always one `gap` apart, whichever widget they belong to.
  panel = {
    height = 34;
    pill = 24;
    gap = 8;
  };

  dock = {
    height = dock.cell + 2 * space.xs;
    cell = 44;
    icon = 32;
    dot = 4;
    menuWidth = 240;
  };

  icon = {
    glyph = (import ./window-controls.nix).geometry.diameter;
    # Stock app artwork tends to fill more of its box than a Material symbol.
    trayArtwork = icon.glyph - 2;
    application = 24;
    launcher = 40;
    folder = 48;
  };

  # How strongly the text colour, or the accent for `selected`, tints a surface.
  tone = {
    hover = 0.08;
    pressed = 0.14;
    track = 0.18;
    selected = 0.24;
  };
}
