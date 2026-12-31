# A KDE colour scheme with GNOME's Catppuccin roles: Crust frames and sidebars,
# Base content, and Surface 0 for anything raised.
{ palette, accent }:
variant:
let
  rgb = source: role: with source.colors.${role}.rgb; "${toString r},${toString g},${toString b}";
  color = rgb palette.${variant};
  ink = rgb palette.mocha "crust";
  roles = background: alternate: {
    BackgroundNormal = color background;
    BackgroundAlternate = color alternate;
    DecorationFocus = color accent;
    DecorationHover = color accent;
    ForegroundNormal = color "text";
    ForegroundInactive = color "subtext0";
    ForegroundActive = color accent;
    ForegroundLink = color "blue";
    ForegroundVisited = color "mauve";
    ForegroundNegative = color "red";
    ForegroundNeutral = color "yellow";
    ForegroundPositive = color "green";
  };
  frame = roles "crust" "mantle";
  raised = roles "surface0" "surface1";
in
{
  # No contrast means no separator lines or outlines.
  KDE = {
    contrast = 0;
    frameContrast = 0;
  };
  "Colors:Window" = frame;
  "Colors:Header" = frame;
  "Colors:Header][Inactive" = frame;
  "Colors:Complementary" = frame;
  "Colors:View" = roles "base" "mantle";
  "Colors:Button" = raised;
  "Colors:Tooltip" = raised;
  "Colors:Selection" = roles accent accent // {
    ForegroundNormal = ink;
    ForegroundInactive = ink;
  };
  # Unfocused windows keep their colours but mute the selection, because KDE
  # draws its text there in the normal colour.
  "ColorEffects:Inactive" = {
    ChangeSelectionColor = true;
    Enable = false;
  };
  "ColorEffects:Disabled" = {
    ContrastAmount = 0.65;
    ContrastEffect = 1;
    IntensityAmount = 0.1;
    IntensityEffect = 2;
  };
  WM = {
    activeBackground = color "crust";
    activeBlend = color "crust";
    activeForeground = color "text";
    inactiveBackground = color "crust";
    inactiveBlend = color "crust";
    inactiveForeground = color "overlay1";
  };
}
