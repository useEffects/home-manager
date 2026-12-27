# Design tokens for the Plasma desktop. The shell theme, window frames, widgets and
# panel all read these values, so a change here restyles every surface at once.
#
# The language is flat and compact: solid fills only, with depth from tone. There
# are no borders, shadows or translucency anywhere.
rec {
  # Point sizes that land on whole pixels at 96 DPI: 11, 12, 13, 14 and 20 px.
  text = {
    caption = 8;
    body = 9;
    label = 10;
    title = 10.5;
    display = 15;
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
    window = 14;
    tile = popover.radius - popover.padding;
  };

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

  panel = {
    height = 34;
    pill = 24;
  };

  # Following GNOME Shell, a glyph covers about 40% of the control around it and
  # half of the distance to its neighbour, so the space does the work.
  icon = {
    glyph = 14;
    toolbar = 16;
    application = 20;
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
