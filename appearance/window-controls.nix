{
  layout = ":minimize,maximize,close";
  diameter = 16;
  iconSize = 12;
  variants = {
    dark = "mocha";
    light = "latte";
  };
  forVariant =
    palette: variant:
    let
      color = flavor: role: palette.${flavor}.colors.${role}.hex;
    in
    {
      frame = color variant "crust";
      icon = color "mocha" "crust";
      buttons = {
        close = color variant "red";
        minimize = color variant "yellow";
        maximize = color variant "green";
      };
    };
}
