{
  lib,
  palette,
  accent,
  variant,
}:

let
  dark = variant == "mocha";
  color = role: palette.${variant}.colors.${role}.hex;
  assign =
    value: names:
    lib.genAttrs (lib.filter (key: key != "") (
      lib.splitString " " (builtins.replaceStrings [ "\n" ] [ " " ] names)
    )) (_: value);
  applicationRoles = lib.mergeAttrsList (
    map
      (editor: {
        "toolbar-header-${editor}" = color "crust";
        "text-toolbar-header-on-background-${editor}" = color "text";
        "highlight-toolbar-tab-underline-${editor}" = color accent;
        "highlight-header-tab-underline-${editor}" = color accent;
      })
      [
        "document"
        "spreadsheet"
        "presentation"
        "pdf"
        "visio"
      ]
  );
  roles = {
    base = ''
      background-normal background-action-panel background-icon-normal
      canvas-anim-pane-background canvas-ruler-background canvas-scroll-thumb
      tab-simple-active-background tool-button-active-background download-widget-background
      menu-background tooltip-background
    '';
    mantle = ''
      background-normal-element background-normal-element-light background-toolbar
      background-toolbar-additional background-pane background-pane-additional
      background-tabbar background-statusbar background-button background-contrast-popover
      highlight-sidebar-item-pressed canvas-background canvas-cell-title-background
      canvas-dark-cell-title canvas-scroll-arrow-hover canvas-scroll-thumb-target-hover
      canvas-anim-pane-play-button-fill tool-button-background
    '';
    crust = ''
      window-background brand-word brand-cell brand-slide brand-pdf brand-draw
      canvas-dark-cell-title-border canvas-scroll-arrow-pressed canvas-scroll-thumb-target-pressed
    '';
    surface0 = ''
      background-toolbar-tab background-notification-popover highlight-button-hover
      highlight-category-button-hover highlight-comment-hover highlight-header-button-hover
      highlight-scroll-track-hover chb-background-checked-hover rb-background-checked-hover
      canvas-cell-title-background-hover canvas-ruler-margins-background canvas-scroll-thumb-hover
      canvas-dark-cell-title-hover canvas-anim-pane-item-fill-hovered canvas-anim-pane-button-fill
      canvas-anim-pane-button-fill-hovered canvas-anim-pane-button-fill-disabled
      tab-default-active-background tool-button-hover-background
      download-item-hover-background menu-item-hover-background
    '';
    surface1 = ''
      background-scroll-thumb border-color-shading border-divider border-sidebar border-sidebar-item
      border-sidebar-icon border-tabbar border-toolbar border-toolbar-active-panel-top border-contrast-popover
      highlight-button-pressed highlight-category-button-pressed highlight-comment-pressed
      highlight-header-button-pressed chb-background-normal-hover rb-background-normal-hover
      canvas-cell-title-border canvas-cell-title-background-selected canvas-dark-cell-title-selected
      canvas-dark-cell-title-border-hover canvas-ruler-border canvas-scroll-thumb-border
      canvas-anim-pane-item-fill-selected canvas-anim-pane-timeline-ruler-outline
      canvas-anim-pane-timeline-ruler-tick canvas-anim-pane-timeline-scroller-fill
      window-border download-progressbar-background download-progressbar-background-item-hover
      menu-separator tab-divider
    '';
    surface2 = ''
      border-regular-control highlight-button-pressed-hover highlight-scroll-thumb-hover
      slider-track-background-normal canvas-page-border canvas-cell-title-border-hover
      canvas-dark-cell-title-border-selected canvas-scroll-thumb-border-hover canvas-scroll-thumb-pressed
      canvas-anim-pane-play-button-outline canvas-anim-pane-timeline-scroller-outline
      canvas-ruler-handle-border-disabled tool-button-pressed-background download-widget-border
      menu-border tooltip-border
    '';
    overlay0 = ''
      chb-border-checked chb-border-normal rb-border-checked rb-border-normal
      canvas-cell-title-border-selected canvas-scroll-thumb-border-pressed
      canvas-scroll-thumb-target canvas-select-all-icon download-scrollbar-handle
      menu-text-item-disabled
    '';
    overlay1 = ''
      border-preview-hover chb-border-checked-hover chb-border-normal-hover
      rb-border-checked-hover rb-border-normal-hover canvas-scroll-arrow canvas-high-contrast-disabled
    '';
    text = ''
      text-normal text-normal-pressed text-pretty text-toolbar-header icon-normal
      icon-normal-pressed icon-toolbar-header icon-gray-primary canvas-cell-title-text
      canvas-high-contrast canvas-ruler-mark canvas-ruler-handle-border tab-simple-active-text
      tab-default-active-text download-ghost-button-text-hover download-ghost-button-text-pressed
      download-ghost-button-text-pressed-item-hover download-label-text menu-text menu-text-item-hover tooltip-text
    '';
    subtext0 = "text-tertiary download-label-text-info";
    subtext1 = "text-secondary icon-gray-secondary download-ghost-button-text download-label-text-info-item-hover";
    green = "icon-success canvas-anim-pane-effect-bar-entrance-fill";
    teal = "canvas-anim-pane-effect-bar-entrance-outline update-progress";
    sapphire = "canvas-anim-pane-effect-bar-path-outline";
    sky = "canvas-anim-pane-effect-bar-path-fill";
    yellow = "canvas-anim-pane-effect-bar-emphasis-fill";
    peach = "canvas-anim-pane-effect-bar-emphasis-outline";
    red = "border-error icon-red text-negative tab-close-hover-dark-background tab-close-hover-light-background canvas-anim-pane-effect-bar-exit-outline";
    maroon = "canvas-anim-pane-effect-bar-exit-fill";
  };
  action = color (if dark then accent else "text");
  hover = color (if dark then "mauve" else "subtext1");
  pressed = color (if dark then "lavender" else "subtext0");
  ink = color (if dark then "crust" else "base");
  focus = color accent;
in
{
  id = "theme-useeffects-catppuccin-${variant}";
  name = "Catppuccin ${if dark then "Mocha" else "Latte"}";
  type = if dark then "dark" else "light";
  colors = lib.mergeAttrsList (
    lib.mapAttrsToList (role: assign (color role)) roles
    ++ [
      applicationRoles
      (assign action ''
        background-accent-button background-primary-button background-primary-dialog-button
        background-fill-button background-notification-badge background-alt-key-hint
        slider-thumb-background-normal canvas-sheet-view-cell-background
      '')
      (assign hover ''
        highlight-accent-button-hover highlight-primary-button-hover highlight-primary-dialog-button-hover
        highlight-fill-button-hover slider-thumb-background-hover canvas-sheet-view-cell-background-hover
      '')
      (assign pressed ''
        highlight-accent-button-pressed highlight-primary-button-pressed highlight-primary-dialog-button-pressed
        highlight-fill-button-pressed slider-thumb-background-active canvas-sheet-view-cell-background-pressed
      '')
      (assign ink ''
        text-inverse text-contrast-background text-alt-key-hint canvas-sheet-view-cell-title-label
        canvas-sheet-view-select-all-icon slider-thumb-border-normal
      '')
      (assign focus ''
        border-control-focus border-button-pressed-focus border-preview-select
        border-fill-input-focused chb-border-checked-focus chb-border-normal-focus rb-border-checked-focus
        rb-border-normal-focus highlight-text-select slider-track-background-filled download-progressbar-chunk
      '')
      (assign (color "blue") "text-link text-link-active text-link-hover text-link-visited icon-blue icon-blue-primary")
      (assign (color "lavender") "icon-blue-secondary")
      (assign "transparent" "border-header-input-focused border-toolbar-z-clear")
      (assign "none" "shadow-side-panel shadow-sidebar-item-pressed shadow-toolbar shadow-toolbar-style-off slider-thumb-shadow")
      {
        background-scrim = "${color "crust"}b3";
        background-loader = color "mantle";
        shadow-contrast-popover = "${color "crust"}00";
        button-normal-opacity = "1";
        logo = color "text";
        tab-editor-theme-type = if dark then "dark" else "light";
        tile-document = color "blue";
        tile-spreadsheet = color "green";
        tile-presentation = color "peach";
        tile-pdf = color "red";
        tile-beta = color "mauve";
      }
    ]
  );
}
