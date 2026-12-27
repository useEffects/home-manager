{
  lib,
  pkgs,
  palette,
  accent,
  flavor,
}:

let
  controls = import ../../appearance/window-controls.nix;
  typography = import ../../appearance/font-settings.nix;
  inherit (typography) pointSizes;
  frame = import ./frames.nix { inherit lib; };
  variants = lib.attrValues controls.variants;
  wallpapers = import ../../wallpapers {
    inherit lib pkgs palette;
    inherit (controls) variants;
  };
  official = pkgs.catppuccin-kde.override {
    flavour = variants;
    accents = [ accent ];
    winDecStyles = [ "modern" ];
  };
  title = value: lib.toUpper (builtins.substring 0 1 value) + builtins.substring 1 (-1) value;
  scheme = variant: "Catppuccin${title variant}${title accent}";
  appearance = variant: "org.useeffects.catppuccin.${variant}";
  style = variant: "catppuccin-flat-${variant}";
  cursor = variant: "catppuccin-${variant}-pink-cursors";
  decoration = variant: "Catppuccin${title variant}-Modern";
  kvantumName = variant: "catppuccin-${variant}-${accent}";
  qtStyle = variant: pkgs.catppuccin-kvantum.override { inherit variant accent; };
  kdeFont =
    family: size: weight:
    "${family},${toString size},-1,5,${toString weight},0,0,0,0,0";
  uiFont = kdeFont typography.sans pointSizes.interface 50;
  fonts = ''
    font=${uiFont}
    menuFont=${uiFont}
    toolBarFont=${uiFont}
    fixed=${kdeFont typography.mono pointSizes.monospace 50}
    smallestReadableFont=${kdeFont typography.sans pointSizes.caption 50}
    [kdeglobals][WM]
    activeFont=${kdeFont typography.sans pointSizes.interface 75}
  '';
  kdeAccent =
    variant:
    lib.concatStringsSep "," (
      lib.map (channel: toString palette.${variant}.colors.${accent}.rgb.${channel}) [
        "r"
        "g"
        "b"
      ]
    );
  paletteNames = variant: ''
    ColorScheme=${scheme variant}
    AccentColor=${kdeAccent variant}
  '';
  decorationSettings = variant: ''
    ButtonsOnLeft=
    ButtonsOnRight=IAX
    library=org.kde.kwin.aurorae
    theme=__aurorae__svg__${decoration variant}
  '';
  styleSettings = variant: ''
    name=${style variant}
  '';
  icons = variant: "Catppuccin-Status-${title variant}";
  variantConfig = variant: ''
    [kdeglobals][General]
    ${paletteNames variant}
    ${fonts}
    [kdeglobals][Icons]
    Theme=${icons variant}
    [kdeglobals][KDE]
    ShowIconsInMenuItems=false
    widgetStyle=kvantum
    [kcminputrc][Mouse]
    cursorTheme=${cursor variant}
    [kwinrc][org.kde.kdecoration2]
    ${decorationSettings variant}
    [plasmarc][Theme]
    ${styleSettings variant}
    [kscreenlockerrc][Greeter]
    WallpaperPlugin=org.kde.image
    [kscreenlockerrc][Greeter][Wallpaper][org.kde.image][General]
    Image=file://${wallpapers.lockScreen}/${variant}.png
  '';
  frameSvg = color: ''
    <svg xmlns="http://www.w3.org/2000/svg" width="10" height="10" viewBox="0 0 10 10">
      <rect id="center" x="0" y="0" width="10" height="10" fill="${color}"/>
    </svg>
  '';
  buttonSvg =
    frame: color:
    let
      inherit (controls.geometry) diameter;
      radius = toString (diameter / 2);
      dimension = toString diameter;
      states = {
        active = 0;
        hover = controls.shade.hover;
        pressed = controls.shade.pressed;
        inactive = 0;
        hover-inactive = controls.shade.hover;
        pressed-inactive = controls.shade.pressed;
        deactivated = controls.shade.pressed;
        deactivated-inactive = controls.shade.pressed;
      };
      circle = ''cx="${radius}" cy="${radius}" r="${radius}"'';
    in
    ''
      <svg xmlns="http://www.w3.org/2000/svg" width="${dimension}" height="${dimension}" viewBox="0 0 ${dimension} ${dimension}">
        ${lib.concatStrings (
          lib.mapAttrsToList (state: shade: ''
            <g id="${state}-center">
              <circle ${circle} fill="${color}"/>
              ${lib.optionalString (
                shade > 0
              ) ''<circle ${circle} fill="${frame}" opacity="${toString shade}"/>''}
            </g>
          '') states
        )}
      </svg>
    '';
  generate =
    variant:
    let
      colors = palette.${variant}.colors;
      chrome = controls.forVariant palette variant;
      name = decoration variant;
      layout = pkgs.replaceVars ./layout.js { wallpaper = "${wallpapers.desktop}/${variant}.png"; };
      info = pkgs.writeText "${appearance variant}.json" (
        builtins.toJSON {
          KPackageStructure = "Plasma/LookAndFeel";
          KPlugin = {
            Id = appearance variant;
            Name = "Catppuccin ${title variant} Status Bar";
            Description = "Catppuccin with a full-width status bar and paired workspace colors";
            Version = "1";
          };
        }
      );
      styleInfo = pkgs.writeText "${style variant}.json" (
        builtins.toJSON {
          KPlugin = {
            Id = style variant;
            Name = "Catppuccin ${title variant} Flat";
            Version = "1";
          };
          "X-Plasma-API" = "5.0";
        }
      );
      popup = frame 12 {
        "" = colors.mantle.hex;
        "mask-" = "#ffffff";
      };
      buttons = frame 7 {
        "normal-" = colors.surface0.hex;
        "hover-" = colors.surface1.hex;
        "pressed-" = colors.surface2.hex;
        "focus-" = colors.${accent}.hex;
        "toolbutton-hover-" = colors.surface0.hex;
        "toolbutton-pressed-" = colors.surface1.hex;
        "toolbutton-focus-" = colors.surface1.hex;
        "mask-normal-" = "#ffffff";
      };
      titleFrame = frame 10 {
        "decoration-" = chrome.frame;
        "decoration-inactive-" = chrome.frame;
      };
      toolbarButtons = frame 6 {
        "tbutton-normal-" = colors.mantle.hex;
        "tbutton-focused-" = colors.surface0.hex;
        "tbutton-pressed-" = colors.surface1.hex;
        "tbutton-toggled-" = colors.surface0.hex;
      };
      titleOffset = toString (3 * controls.geometry.diameter + 2 * controls.geometry.gap);
      folderIcons = import ./icons.nix { inherit lib pkgs; } {
        name = icons variant;
        color = colors.${accent}.hex;
        shadow = colors.surface2.hex;
        foreground = chrome.frame;
        dark = variant != "latte";
      };
    in
    ''
      theme="$out/share/plasma/look-and-feel/${appearance variant}"
      install -Dm644 ${info} "$theme/metadata.json"
      install -Dm644 ${layout} "$theme/contents/layouts/org.kde.plasma.desktop-layout.js"
      install -Dm644 ${pkgs.writeText "catppuccin-plasma-defaults" (variantConfig variant)} "$theme/contents/defaults"
      dest="$out/share/plasma/desktoptheme/${style variant}"
      install -Dm644 ${styleInfo} "$dest/metadata.json"
      install -Dm644 ${pkgs.writeText "plasma-panel-background.svg" (frameSvg chrome.frame)} "$dest/widgets/panel-background.svg"
      install -Dm644 ${pkgs.writeText "plasma-dialog-background.svg" popup} "$dest/dialogs/background.svg"
      install -Dm644 ${pkgs.writeText "plasma-button.svg" buttons} "$dest/widgets/button.svg"
      ln -s ${official}/share/color-schemes/${scheme variant}.colors "$dest/colors"

      qt="$out/share/Kvantum/${kvantumName variant}"
      cp -r --no-preserve=mode ${qtStyle variant}/share/Kvantum/${kvantumName variant} "$qt"
      substituteInPlace "$qt/${kvantumName variant}.kvconfig" \
        --replace-fail 'scroll_width=8' 'scroll_width=6' \
        --replace-fail 'animate_states=false' 'animate_states=true' \
        --replace-fail 'group_toolbar_buttons=false' $'group_toolbar_buttons=false\ntoolbar_interior_spacing=6\ntoolbar_item_spacing=4' \
        --replace-fail '[ToolbarButton]' $'[ToolbarButton]\nframe.top=6\nframe.bottom=6\nframe.left=6\nframe.right=6'
      python ${./kvantum-frames.py} "$qt/${kvantumName variant}.svg" \
        ${pkgs.writeText "catppuccin-qt-toolbar-button.svg" toolbarButtons}

      src=${official}/share/aurorae/themes/${name}
      dest="$out/share/aurorae/themes/${name}"
      mkdir -p "$dest"
      cp "$src/"* "$dest/"
      chmod u+w "$dest/${name}rc" "$dest/decoration.svg" "$dest/"*.svg
      substituteInPlace "$dest/${name}rc" \
        --replace-fail 'ButtonHeight=37' 'ButtonHeight=${toString controls.geometry.diameter}' \
        --replace-fail 'ButtonWidth=37' 'ButtonWidth=${toString controls.geometry.diameter}' \
        --replace-fail 'ButtonSpacing=0' 'ButtonSpacing=${toString controls.geometry.gap}' \
        --replace-fail 'ButtonMarginTop=0' $'ButtonMarginTop=10\nButtonMarginTopMaximized=10' \
        --replace-fail 'TitleHeight=26' 'TitleHeight=36' \
        --replace-fail 'TitleEdgeLeft=0' 'TitleEdgeLeft=12' \
        --replace-fail 'TitleEdgeRight=0' 'TitleEdgeRight=12' \
        --replace-fail 'TitleEdgeLeftMaximized=0' 'TitleEdgeLeftMaximized=12' \
        --replace-fail 'TitleEdgeRightMaximized=0' 'TitleEdgeRightMaximized=12' \
        --replace-fail 'TitleBorderLeft=0' 'TitleBorderLeft=${titleOffset}' \
        --replace-fail 'TitleBorderRight=-105' 'TitleBorderRight=0' \
        --replace-fail 'PaddingBottom=65' 'PaddingBottom=0' \
        --replace-fail 'PaddingLeft=53' 'PaddingLeft=0' \
        --replace-fail 'PaddingRight=53' 'PaddingRight=0' \
        --replace-fail 'PaddingTop=43' 'PaddingTop=0'
      cp ${pkgs.writeText "plasma-title-frame.svg" titleFrame} "$dest/decoration.svg"
      ${lib.concatMapStrings (button: ''
        cp ${
          pkgs.writeText "${button}.svg" (buttonSvg chrome.frame chrome.buttons.${button})
        } "$dest/${button}.svg"
      '') (builtins.attrNames chrome.buttons)}
      cp "$dest/maximize.svg" "$dest/restore.svg"
      install -Dm644 ${official}/share/color-schemes/${scheme variant}.colors \
        "$out/share/color-schemes/${scheme variant}.colors"
      ${folderIcons}
    '';
in
{
  package = pkgs.runCommand "catppuccin-plasma-appearance" { nativeBuildInputs = [ pkgs.python3 ]; } (
    ''
      mkdir -p "$out/share/Kvantum"
      install -Dm644 ${official.src}/LICENSE "$out/share/doc/catppuccin-plasma-appearance/kde.LICENSE"
      install -Dm644 ${(qtStyle "mocha").src}/LICENSE "$out/share/doc/catppuccin-plasma-appearance/kvantum.LICENSE"
    ''
    + lib.concatMapStrings generate variants
  );
  defaults = {
    "kde-mimeapps.list" = pkgs.writeText "catppuccin-kde-mimeapps" ''
      [Default Applications]
      inode/directory=org.kde.dolphin.desktop;
      [Removed Associations]
      inode/directory=org.gnome.Nautilus.desktop;
    '';
    kdeglobals = pkgs.runCommand "catppuccin-kdeglobals" { } ''
      cat ${official}/share/color-schemes/${scheme flavor}.colors > "$out"
      cat >> "$out" <<'EOF'
      [General]
      ${paletteNames flavor}
      ${lib.replaceStrings [ "[kdeglobals][WM]" ] [ "[WM]" ] fonts}
      [KDE]
      LookAndFeelPackage=${appearance flavor}
      widgetStyle=kvantum
      ShowIconsInMenuItems=false
      [Icons]
      Theme=${icons flavor}
      EOF
    '';
    kwinrc = pkgs.writeText "catppuccin-kwinrc" ''
      [org.kde.kdecoration2]
      ${decorationSettings flavor}
      [Desktops]
      Number=2
      Rows=1
      [ModifierOnlyShortcuts]
      Meta=org.kde.kglobalaccel,/component/kwin,org.kde.kglobalaccel.Component,invokeShortcut,Overview
    '';
    plasmarc = pkgs.writeText "catppuccin-plasmarc" ''
      [Theme]
      ${styleSettings flavor}
    '';
    kcminputrc = pkgs.writeText "catppuccin-kcminputrc" ''
      [Mouse]
      cursorTheme=${cursor flavor}
      cursorSize=24
    '';
    kscreenlockerrc = pkgs.writeText "catppuccin-kscreenlockerrc" ''
      [Greeter]
      WallpaperPlugin=org.kde.image
      [Greeter][Wallpaper][org.kde.image][General]
      Image=file://${wallpapers.lockScreen}/${flavor}.png
    '';
    "Kvantum/kvantum.kvconfig" = pkgs.writeText "catppuccin-qt-style" ''
      [General]
      theme=${kvantumName flavor}
    '';
    dolphinrc = pkgs.writeText "catppuccin-dolphin" ''
      [General]
      ShowStatusBar=Disabled
      ShowFullPath=false
      ShowFullPathInTitlebar=false
      ShowZoomSlider=false
      [MainWindow]
      MenuBar=Disabled
      [IconsMode]
      IconSize=32
      PreviewSize=32
      [PlacesPanel]
      IconSize=16
      [Toolbar mainToolBar]
      IconSize=16
      ToolButtonStyle=IconOnly
    '';
    kded6rc = pkgs.writeText "catppuccin-kded" ''
      [Module-gtkconfig]
      autoload=false
    '';
  };
}
