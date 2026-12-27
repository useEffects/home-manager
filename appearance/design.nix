# Design tokens for the Plasma desktop. The shell theme, window frames, widgets and
# panel all read these values, so a change here restyles every surface at once.
#
# The language is flat and compact: solid fills only, with depth from tone. There
# are no borders, shadows or translucency anywhere.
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

  # Icons in the bar are always one `gap` apart, whichever widget they belong to.
  panel = {
    height = 34;
    pill = 24;
    gap = 8;
  };

  # Glyphs are drawn inside a margin, unlike app icons, so `status` and `tray` look
  # the same size next to each other.
  icon = {
    status = 16;
    tray = 14;
    control = 16;
    toolbar = 16;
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
