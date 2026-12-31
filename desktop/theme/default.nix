{
  lib,
  pkgs,
  palette,
  accent,
  flavor,
}:

let
  design = import ../../appearance/design.nix;
  families = import ../../appearance/font-settings.nix;
  inherit (import ../../appearance/window-controls.nix) geometry variants;
  wallpapers = import ../../wallpapers {
    inherit
      lib
      pkgs
      palette
      variants
      ;
  };
  colors = import ./colors.nix { inherit palette accent; };
  icons = import ./icons.nix {
    inherit
      lib
      pkgs
      palette
      accent
      ;
  };

  title = value: lib.toUpper (builtins.substring 0 1 value) + builtins.substring 1 (-1) value;
  scheme = variant: "Catppuccin${title variant}";
  iconTheme = variant: "Catppuccin-${title variant}";
  lookAndFeel = variant: "org.useeffects.catppuccin.${variant}";
  wallpaperName = "CatppuccinRibbon";
  wallpaperMetadata = pkgs.writeText "${wallpaperName}.json" (
    builtins.toJSON {
      KPlugin = {
        Id = wallpaperName;
        Name = "Catppuccin Ribbon";
      };
    }
  );
  ini = lib.generators.toINI { mkSectionName = lib.id; };
  file = name: settings: pkgs.writeText "catppuccin-plasma-${baseNameOf name}" (ini settings);
  dolphin = pkgs.kdePackages.dolphin.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (pkgs.replaceVars ./dolphin-places-inset.patch {
        horizontal = toString design.space.lg;
        vertical = toString design.space.md;
      })
      (pkgs.replaceVars ./dolphin-flat-items.patch {
        selected = toString design.tone.selected;
      })
    ];
  });

  font =
    family: size: weight:
    "${family},${toString size},-1,5,${toString weight},0,0,0,0,0";
  text = font families.sans design.text.label 50;
  fonts = {
    font = text;
    menuFont = text;
    toolBarFont = text;
    fixed = font families.mono design.text.label 50;
    smallestReadableFont = font families.sans design.text.caption 50;
  };
  titleFont.activeFont = font families.sans design.text.label 75;

  decoration = {
    library = "org.kde.klassy";
    theme = "Klassy";
    ButtonsOnLeft = "";
    ButtonsOnRight = "IAX";
    BorderSize = "None";
    BorderSizeAuto = false;
  };
  greeter = variant: "file://${wallpapers.lockScreen}/${variant}.png";
  # Everything that differs between the palettes, as KDE config files.
  appearance = variant: {
    kdeglobals = {
      General = fonts // {
        ColorScheme = scheme variant;
      };
      Icons.Theme = iconTheme variant;
      KDE = {
        ShowIconsInMenuItems = true;
        widgetStyle = "Klassy";
      };
      WM = titleFont;
    };
    kcminputrc.Mouse.cursorTheme = "catppuccin-${variant}-pink-cursors";
    kwinrc."org.kde.kdecoration2" = decoration;
    plasmarc.Theme.name = "catppuccin";
    kscreenlockerrc = {
      Greeter.WallpaperPlugin = "org.kde.image";
      "Greeter][Wallpaper][org.kde.image][General".Image = greeter variant;
    };
  };
  # A look-and-feel package keeps the same values in one file, prefixed by file name.
  packaged =
    variant:
    pkgs.writeText "${lookAndFeel variant}-defaults" (
      lib.concatStrings (
        lib.mapAttrsToList (
          name: settings: ini (lib.mapAttrs' (section: lib.nameValuePair "${name}][${section}") settings)
        ) (appearance variant)
      )
      + ini { Wallpaper.Image = wallpaperName; }
    );

  generate = variant: ''
    package="$out/share/plasma/look-and-feel/${lookAndFeel variant}"
    install -Dm644 ${
      pkgs.writeText "${lookAndFeel variant}.json" (
        builtins.toJSON {
          KPackageStructure = "Plasma/LookAndFeel";
          KPlugin = {
            Id = lookAndFeel variant;
            Name = "Catppuccin ${title variant}";
            Version = "2";
          };
        }
      )
    } "$package/metadata.json"
    install -Dm644 ${
      pkgs.replaceVars ../layout.js {
        height = toString design.panel.height;
      }
    } "$package/contents/layouts/org.kde.plasma.desktop-layout.js"
    install -Dm644 ${packaged variant} "$package/contents/defaults"
    install -Dm644 ${
      file "${variant}.colors" (
        colors variant
        // {
          General = {
            ColorScheme = scheme variant;
            Name = "Catppuccin ${title variant}";
          };
        }
      )
    } "$out/share/color-schemes/${scheme variant}.colors"
    ${icons (iconTheme variant) variant}
  '';

  # Window buttons reuse the scheme's warning, positive and negative colours.
  buttonColors =
    state:
    lib.mapAttrs'
      (
        button: role:
        lib.nameValuePair "ButtonOverrideColors${state}${button}" (
          builtins.toJSON (
            lib.genAttrs [ "BackgroundNormal" "BackgroundHover" "BackgroundPress" ] (_: [ "${role}Text" ])
          )
        )
      )
      {
        Minimize = "Neutral";
        Maximize = "Positive";
        Close = "Negative";
      };
  eachState =
    settings:
    lib.concatMapAttrs (name: value: {
      "${name}Active" = value;
      "${name}Inactive" = value;
    }) settings;
in
{
  package =
    pkgs.runCommand "catppuccin-plasma-appearance"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.desktop-file-utils
        ];
      }
      (
        ''
          # Plasma resolves missing per-screen images through the active look-and-feel.
          wallpaper="$out/share/wallpapers/${wallpaperName}"
          install -Dm644 ${wallpaperMetadata} "$wallpaper/metadata.json"
          install -Dm644 ${wallpapers.desktop}/latte.png "$wallpaper/contents/images/3840x2160.png"
          install -Dm644 ${wallpapers.desktop}/mocha.png "$wallpaper/contents/images_dark/3840x2160.png"

          theme="$out/share/plasma/desktoptheme/catppuccin"
          mkdir -p "$theme"
          python3 ${./surfaces.py} ${pkgs.writeText "design.json" (builtins.toJSON design)} "$theme"
          cp ${
            pkgs.writeText "metadata.json" (
              builtins.toJSON {
                KPlugin = {
                  Id = "catppuccin";
                  Name = "Catppuccin Flat";
                  Version = "2";
                };
                "X-Plasma-API" = "5.0";
              }
            )
          } "$theme/metadata.json"
          cp ${
            file "theme" (
              lib.genAttrs [ "BlurBehindEffect" "ContrastEffect" "AdaptiveTransparency" ] (_: {
                enabled = false;
              })
            )
          } "$theme/plasmarc"
        ''
        # One file manager in Plasma: Dolphin answers to "Files", GNOME's stays in GNOME.
        + ''
              applications="$out/share/applications"
              install -Dm644 ${dolphin}/share/applications/org.kde.dolphin.desktop -t "$applications"
              # KRunner averages a score over every matching keyword, so fewer keywords rank higher.
          desktop-file-edit --set-name=Files --set-generic-name=Dolphin \
            --set-key=Keywords --set-value="Dolphin;Folders;Finder;Explorer;" \
            --set-key=Exec --set-value="${lib.getExe' dolphin "dolphin"} %u" \
            "$applications/org.kde.dolphin.desktop"
              cp ${
                pkgs.writeText "org.gnome.Nautilus.desktop" (ini {
                  "Desktop Entry" = {
                    Type = "Application";
                    Name = "Files";
                    Exec = "nautilus --new-window %U";
                    NoDisplay = true;
                  };
                })
              } "$applications/org.gnome.Nautilus.desktop"
        ''
        + lib.concatMapStrings generate (lib.attrValues variants)
      );

  defaults = lib.mapAttrs file (
    lib.recursiveUpdate (appearance flavor) {
      kdeglobals = colors flavor // {
        General = fonts // {
          ColorScheme = scheme flavor;
        };
        KDE = (colors flavor).KDE // {
          LookAndFeelPackage = lookAndFeel flavor;
          widgetStyle = "Klassy";
        };
        WM = (colors flavor).WM // titleFont;
      };
      kcminputrc = {
        Mouse.cursorSize = 24;
        # GNOME's default; a mouse wheel keeps the classic direction there too.
        "Libinput][Defaults][Touchpad".NaturalScroll = true;
      };
      kwinrc = {
        Desktops = {
          Number = 2;
          Rows = 1;
        };
        Plugins = {
          blurEnabled = false;
          catppuccin-focus-outlineEnabled = true;
          contrastEnabled = false;
          # Replaced by the custom Overview effect.
          overviewEnabled = false;
          # The glow that grows while the pointer nears a hot corner.
          screenedgeEnabled = false;
        };
        TabBox.LayoutName = (lib.importJSON ../extensions/overview/tabbox.json).KPlugin.Id;
      };
      "klassy/klassyrc" = {
        Global.LookAndFeelSet = "none";
        Style = {
          FrameCornerRadius = "FCR_Custom";
          FrameCustomCornerRadius = design.radius.control;
          # Hover states change at once instead of fading.
          AnimationsEnabled = false;
          ViewDrawFocusIndicator = false;
          ToolBarDrawItemSeparator = false;
          ScrollBarAddLineButtons = 0;
          ScrollBarSubLineButtons = 0;
          SliderDrawTickMarks = false;
        };
        Windeco = {
          ButtonShape = "ShapeSmallCircle";
          # The patched compact preset takes its diameter and pitch from the shared tokens.
          IconSize = "IconSmallMedium";
          WindowCornerRadius = design.radius.window;
          # Without side or bottom decorations those corners are the app's pixels.
          RoundAllCornersWhenNoBorders = false;
          DrawTitleBarSeparator = false;
          ColorizeWindowOutlineWithButton = false;
        };
        ButtonSizing = {
          ButtonSpacingLeft = 0;
          ButtonSpacingRight = 0;
        };
        ButtonBehaviour = eachState (
          {
            ShowBackgroundNormally = true;
            ShowCloseBackgroundNormally = true;
          }
          # Plain circles in every state.
          // lib.genAttrs (lib.concatMap
            (kind: [
              "Show${kind}Normally"
              "Show${kind}OnHover"
              "Show${kind}OnPress"
            ])
            [
              "Icon"
              "CloseIcon"
            ]
          ) (_: false)
        );
        ButtonColors =
          eachState {
            ButtonBackgroundOpacity = 100;
            AdjustBackgroundColorOnPoorContrast = false;
          }
          // buttonColors "Active"
          // buttonColors "Inactive";
        TitleBarSpacing = {
          TitleBarTopMargin = design.space.sm;
          TitleBarBottomMargin = design.space.sm;
          LockTitleBarTopBottomMargins = false;
          TitleBarLeftMargin = design.space.md;
          TitleBarRightMargin = design.space.md;
        };
        WindowOutlineStyle = eachState { WindowOutlineStyle = "WindowOutlineNone"; };
        ShadowStyle = eachState { ShadowSize = "ShadowNone"; };
      };
      breezerc.Common.ShadowSize = "ShadowNone";
      # No tooltips in the bar; every widget there opens on click.
      plasmarc.PlasmaToolTips.Delay = -1;
      dolphinrc = rec {
        General = {
          ShowStatusBar = "Disabled";
          ShowSelectionToggle = false;
          ShowFullPath = false;
          ShowFullPathInTitlebar = false;
        };
        MainWindow.MenuBar = "Disabled";
        "MainWindow][Toolbar mainToolBar" = {
          ToolButtonStyle = "IconOnly";
          IconSize = geometry.diameter;
        };
        IconsMode = {
          IconSize = 32;
          PreviewSize = 32;
          TextWidthIndex = 2;
        };
        CompactMode.PreviewSize = 22;
        DetailsMode = {
          inherit (CompactMode) PreviewSize;
          LeftPadding = design.space.lg;
          RightPadding = design.space.lg;
        };
        PlacesPanel.IconSize = geometry.diameter;
      };
      # GTK follows the Home Manager theme shared with GNOME; KDE's sync would rewrite
      # its files and dconf. KDE Frameworks 6 still reads this from kded5rc.
      kded5rc."Module-gtkconfig".autoload = false;
      "kde-mimeapps.list" = {
        "Default Applications"."inode/directory" = "org.kde.dolphin.desktop;";
        "Removed Associations"."inode/directory" = "org.gnome.Nautilus.desktop;";
      };
    }
  );
}
