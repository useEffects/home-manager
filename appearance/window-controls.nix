let
  buttonRoles = [
    {
      name = "minimize";
      swatch = "yellow";
    }
    {
      name = "maximize";
      swatch = "green";
    }
    {
      name = "close";
      swatch = "red";
    }
  ];
in
{
  layout = ":${builtins.concatStringsSep "," (map (button: button.name) buttonRoles)}";
  geometry = rec {
    diameter = 16;
    gap = 8;
    pitch = diameter + gap;
  };
  shade = {
    hover = 0.10;
    pressed = 0.25;
  };
  variants = {
    dark = "mocha";
    light = "latte";
  };
  forVariant =
    palette: variant:
    let
      color = role: palette.${variant}.colors.${role}.hex;
    in
    {
      frame = color "crust";
      foreground = color "text";
      buttons = builtins.listToAttrs (
        map (button: {
          inherit (button) name;
          value = color button.swatch;
        }) buttonRoles
      );
    };
}
