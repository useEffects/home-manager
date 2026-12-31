{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) flavor accent sources;
  palette = lib.importJSON "${sources.palette}/palette.json";
  colors = variant: lib.mapAttrs (_: color: color.hex) palette.${variant}.colors;
  design = import ../../appearance/design.nix;
  typography = import ../../appearance/font-settings.nix;
  windowControls = import ../../appearance/window-controls.nix;
  windowStyle = windowControls.forVariant palette;
  wallpapers = import ../../wallpapers {
    inherit lib pkgs palette;
    inherit (windowControls) variants;
  };
  panelThemeDir = "gnome-shell/extensions/${(lib.importJSON ./panel-theme/metadata.json).uuid}";
  panelColors = [
    "accent"
    "blue"
    "frame"
    "green"
    "maroon"
    "mauve"
    "on-accent"
    "peach"
    "red"
    "sapphire"
    "surface0"
    "surface1"
    "teal"
    "text"
    "yellow"
  ];
  panelCss =
    p: frame:
    let
      tokens = p // {
        inherit frame;
        accent = p.${accent};
        on-accent = (colors "mocha").crust;
      };
    in
    builtins.replaceStrings (map (name: "@${name}@") panelColors) (map (
      name: tokens.${name}
    ) panelColors) (builtins.readFile ./panel.css);
  panelStylesheet =
    variant:
    let
      p = colors variant;
    in
    pkgs.writeText "catppuccin-panel-${variant}.css" (
      panelCss p (windowStyle variant).frame
      + import ./quick-settings.nix {
        inherit lib;
        colors = p;
        flavor = variant;
        onAccent = (colors "mocha").crust;
      }
      + ''
        .catppuccin-lock-wallpaper {
          background-color: ${p.base};
          background-image: url("file://${wallpapers.lockScreen}/${variant}.png");
          background-size: cover;
        }

        .catppuccin-lock-screen .unlock-dialog-clock {
          color: ${p.text};
          padding-bottom: 7em;
          spacing: 16px;
        }

        .catppuccin-lock-screen .unlock-dialog-clock-hint {
          padding-top: 0;
        }
      ''
    );
  gtkTheme =
    variant:
    import ../../appearance/gtk-theme.nix {
      inherit
        pkgs
        lib
        variant
        accent
        ;
    };

  trafficLights =
    button: buttonWidth: style:
    let
      diameter = toString windowControls.geometry.diameter;
    in
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        control: background:
        let
          selector = button control;
          circle = pkgs.writeText "catppuccin-${control}-circle.svg" ''
            <svg xmlns="http://www.w3.org/2000/svg" width="${diameter}" height="${diameter}" viewBox="0 0 2 2">
              <circle cx="1" cy="1" r="1" fill="${background}"/>
            </svg>
          '';
        in
        ''
          ${selector}, ${selector}:hover, ${selector}:active {
            background: none;
            box-shadow: none;
            min-width: ${toString buttonWidth}px;
            margin-left: 0;
            margin-right: 0;
            padding-left: 0;
            padding-right: 0;
            border-left-width: 0;
            border-right-width: 0;
          }

          ${selector} > image, ${selector}:hover > image, ${selector}:active > image {
            background-color: transparent;
            background-image: url("file://${circle}");
            background-position: center;
            background-repeat: no-repeat;
            background-size: ${diameter}px ${diameter}px;
            color: transparent;
          }

          ${selector}:hover > image { opacity: ${toString (1.0 - windowControls.shade.hover)}; }
          ${selector}:active > image { opacity: ${toString (1.0 - windowControls.shade.pressed)}; }
        ''
      ) style.buttons
    );

  # In GTK the border counts separately from padding, unlike Plasma's frame inset.
  gtkPopupInset = "${toString (design.popover.padding - design.hairline)}px";
  gtkPopupShadow = variant: role: opacity: ''
    box-shadow: 0 ${toString design.hairline}px ${toString design.space.sm}px alpha(${(colors variant).${role}}, ${toString opacity});
  '';
  gtkPopupEdge = variant: role: opacity: ''
    border: ${toString design.hairline}px solid ${(colors variant).${role}};
    ${gtkPopupShadow variant role opacity}
  '';
  gtkPopupChrome = variant: ''
    background-color: ${(colors variant).base};
    background-image: none;
    transition: none;
    ${gtkPopupEdge variant "surface0" design.tone.track}
  '';

  gtk3Style =
    variant:
    let
      theme = gtkTheme variant;
      style = windowStyle variant;
      passiveShadow = gtkPopupShadow variant "surface0" design.tone.track;
      activeShadow = gtkPopupShadow variant accent design.tone.selected;
    in
    ''
      @import url("file://${theme.package}/share/themes/${theme.name}/gtk-3.0/gtk.css");

      ${import ../../appearance/gtk-tabs.nix {
        inherit lib accent;
        colors = colors variant;
      }}

      window.background:not(.popup), window.background:not(.popup):backdrop,
      headerbar, headerbar:backdrop, .titlebar, .titlebar:backdrop,
      .titlebar.default-decoration, .titlebar.default-decoration:backdrop {
        background-color: ${style.frame};
        background-image: none;
        border-color: transparent;
        box-shadow: none;
        color: ${style.foreground};
      }

      ${
        # GtkHeaderBar's internal GtkBox supplies 6 px of spacing in GTK 3.
        trafficLights (
          control: "button.titlebutton.${control}:not(.suggested-action):not(.destructive-action)"
        ) (windowControls.geometry.pitch - 6) style
      }

      menu, .csd menu, popover.background, .csd popover.background,
      popover.background:backdrop, .csd popover.background:backdrop {
        ${gtkPopupChrome variant}
        border-radius: ${toString design.popover.radius}px;
        margin: 0;
        padding: ${gtkPopupInset};
      }

      menu:not(:backdrop), .csd menu:not(:backdrop),
      popover.background:not(:backdrop), .csd popover.background:not(:backdrop) {
        ${gtkPopupEdge variant accent design.tone.selected}
      }

      tooltip.background, tooltip.background.csd {
        ${gtkPopupChrome variant}
        color: ${(colors variant).text};
        border-radius: ${toString design.radius.tile}px;
        margin: 0;
        padding: ${gtkPopupInset};
      }

      popover.background > stack, tooltip > box {
        margin: 0;
        padding: 0;
      }

      /* GtkWindow reserves room only for its decoration node's drop shadow. */
      menu, menu:not(:backdrop), .csd menu, .csd menu:not(:backdrop),
      tooltip.background, tooltip.background.csd {
        box-shadow: none;
      }

      window.popup.csd decoration {
        border-radius: ${toString design.popover.radius}px;
        ${passiveShadow}
      }

      window.popup.csd:not(:backdrop) decoration {
        ${activeShadow}
      }

      tooltip.csd decoration {
        border-radius: ${toString design.radius.tile}px;
        ${passiveShadow}
      }
    '';

  gtk4Style =
    scheme: variant:
    let
      theme = gtkTheme variant;
      p = colors variant;
      style = windowStyle variant;
    in
    ''
      @media (prefers-color-scheme: ${scheme}) and (prefers-contrast: no-preference) {
        @import url("file://${theme.package}/share/themes/${theme.name}/gtk-4.0/gtk.css");

        ${import ../../appearance/gtk-tabs.nix {
          inherit lib accent;
          colors = p;
          gtk4 = true;
        }}

        :root {
          --window-bg-color: ${style.frame};
          --window-fg-color: ${style.foreground};
          --view-bg-color: ${p.base};
          --view-fg-color: ${p.text};
          --headerbar-bg-color: ${style.frame};
          --headerbar-backdrop-color: ${style.frame};
          --headerbar-fg-color: ${style.foreground};
          --headerbar-border-color: transparent;
          --popover-bg-color: ${p.base};
          --popover-fg-color: ${p.text};
          --sidebar-bg-color: ${p.base};
          --sidebar-fg-color: ${p.text};
          --card-bg-color: ${p.base};
          --card-fg-color: ${p.text};
          --dialog-bg-color: ${p.base};
          --dialog-fg-color: ${p.text};
          --accent-bg-color: ${p.${accent}};
          --accent-fg-color: ${(colors "mocha").crust};
        }

        window.background, window.background:backdrop {
          background-color: var(--window-bg-color);
          color: var(--window-fg-color);
        }

        headerbar, headerbar:backdrop {
          background-color: var(--headerbar-bg-color);
          background-image: none;
        }

        headerbar, headerbar.default-decoration, .card, .boxed-list {
          border-color: transparent;
          box-shadow: none;
        }

        popover > contents, popover > arrow, tooltip.background {
          ${gtkPopupChrome variant}
          color: ${p.text};
        }

        popover > contents {
          border-radius: ${toString design.popover.radius}px;
          padding: ${gtkPopupInset};
        }

        popover:not(:backdrop) > contents, popover:not(:backdrop) > arrow {
          ${gtkPopupEdge variant accent design.tone.selected}
        }

        tooltip.background {
          border-radius: ${toString design.radius.tile}px;
          margin: 0;
          padding: ${gtkPopupInset};
        }

        windowcontrols {
          border-spacing: 0;
        }

        ${trafficLights (
          control: "windowcontrols > button.${control}:not(.suggested-action):not(.destructive-action)"
        ) windowControls.geometry.pitch style}
      }
    '';

  shellName =
    variant:
    let
      # User Themes only reloads when the selected name changes.
      revision = builtins.substring 0 8 (
        builtins.baseNameOf (builtins.unsafeDiscardStringContext "${shellTheme variant}")
      );
    in
    "${(gtkTheme variant).name}-shell-${revision}";
  shellTheme =
    variant:
    let
      theme = gtkTheme variant;
      p = colors variant;
      upstream = "${theme.package}/share/themes/${theme.name}/gnome-shell";
    in
    pkgs.runCommandLocal "${theme.name}-shell" { } ''
      mkdir -p "$out"
      ln -s ${upstream}/assets "$out/assets"

      # GNOME 51 uses different classes for the split toggle and its arrow.
      substitute ${upstream}/gnome-shell.css "$out/gnome-shell.css" \
        --replace-fail ".quick-menu-toggle" ".quick-toggle-has-menu" \
        --replace-fail ".quick-toggle-arrow" ".quick-toggle-menu-button" \
        --replace-fail ".quick-toggle:rtr" ".quick-toggle:rtl"

      cat >> "$out/gnome-shell.css" <<'EOF'

      .quick-settings, .quick-toggle-menu,
      .search-section-content, .window-caption, .app-folder-dialog {
        background-color: ${p.base};
        color: ${p.text};
        box-shadow: none;
        border: none;
      }

      #overviewGroup {
        background-color: ${p.base};
        color: ${p.text};
      }

      #dash .dash-background {
        background-color: ${p.base};
        border: none;
        box-shadow: none;
      }

      .dash-label {
        background-color: ${p.surface0};
        color: ${p.text};
      }

      .quick-settings .quick-toggle,
      .search-entry {
        background-color: ${p.mantle};
        color: ${p.text};
      }

      #searchResults .overview-tile, #searchResults .grid-search-result,
      .list-search-result, .apps-scroll-view .overview-tile,
      .app-folder-dialog .overview-tile {
        background-color: transparent;
        border: none;
        box-shadow: none;
        color: ${p.text};
      }

      .quick-settings .quick-toggle:hover, .list-search-result:hover,
      #searchResults .overview-tile:hover, #searchResults .overview-tile:focus,
      #searchResults .overview-tile:selected,
      #searchResults .grid-search-result:hover, #searchResults .grid-search-result:focus,
      #searchResults .grid-search-result:selected,
      .list-search-result:focus, .list-search-result:selected, .apps-scroll-view .overview-tile:hover,
      .apps-scroll-view .overview-tile:focus, .app-folder-dialog .overview-tile:hover,
      .app-folder-dialog .overview-tile:focus,
      #dash .dash-item-container .overview-tile:hover .overview-icon,
      #dash .dash-item-container .show-apps:hover .overview-icon {
        background-color: ${p.surface1};
        color: ${p.text};
      }

      .quick-settings .quick-toggle:checked,
      .quick-settings .quick-toggle:checked:hover,
      #dash .dash-item-container .show-apps:checked .overview-icon {
        background-color: ${p.${accent}};
        color: ${(colors "mocha").crust};
      }

      .app-grid-running-dot {
        background-color: ${p.${accent}};
      }
      EOF

      # User Themes can reload before the separate lock-screen extension is discovered.
      cat ${panelStylesheet variant} >> "$out/gnome-shell.css"
    '';
in
{
  gtk = {
    enable = true;
    colorScheme = if flavor == "latte" then "light" else "dark";
    font = {
      name = typography.sans;
      package = pkgs.inter;
      size = typography.pointSizes.interface;
    };
    theme = gtkTheme flavor;
    gtk2 = {
      theme = null;
      extraConfig = import ../../appearance/gtk2-style.nix {
        inherit lib pkgs accent;
        colors = colors flavor;
        accentForeground = (colors "mocha").crust;
      };
    };
    gtk3 = {
      extraConfig.gtk-decoration-layout = windowControls.layout;
      # Some bundled apps set GTK_THEME themselves; user CSS still takes precedence.
      extraCss = gtk3Style flavor;
    };
    gtk4 = {
      theme = null;
      colorScheme = null;
      extraConfig.gtk-decoration-layout = windowControls.layout;
      # GTK keeps user CSS in memory. Keep both palettes in that same stylesheet.
      extraCss = lib.concatStrings (lib.mapAttrsToList gtk4Style windowControls.variants);
    };
  };

  systemd.user.sessionVariables.GTK2_RC_FILES = config.gtk.gtk2.configLocation;

  # User Themes resolves the selected CSS as soon as dconf changes.
  home.activation.gnomeThemeFilesLinked =
    lib.hm.dag.entryBetween [ "dconfSettings" ] [ "linkGeneration" ]
      "";
  dconf.settings = {
    "org/gnome/shell/extensions/user-theme".name = shellName flavor;
    "org/gnome/desktop/background" = {
      picture-uri = "file://${wallpapers.desktop}/${windowControls.variants.light}.png";
      picture-uri-dark = "file://${wallpapers.desktop}/${windowControls.variants.dark}.png";
    };
  };
  xdg.dataFile = {
    "${panelThemeDir}/app-tray.js".source = ./panel-theme/app-tray.js;
    "${panelThemeDir}/audio-spectrum.js".source = ./panel-theme/audio-spectrum.js;
    "${panelThemeDir}/extension.js".source = ./panel-theme/extension.js;
    "${panelThemeDir}/lock-wallpaper.js".source = ./panel-theme/lock-wallpaper.js;
    "${panelThemeDir}/metadata.json".source = ./panel-theme/metadata.json;
    "${panelThemeDir}/notifications.js".source = ./panel-theme/notifications.js;
    "${panelThemeDir}/music-wave.js".source = pkgs.replaceVars ./panel-theme/music-wave.js {
      parec = lib.getExe' pkgs.pulseaudio "parec";
      DEFAULT_MONITOR = null;
    };
  }
  // lib.mapAttrs' (
    scheme: variant:
    lib.nameValuePair "catppuccin/gtk-3.0/${scheme}.css" {
      source = pkgs.writeText "catppuccin-gtk3-${variant}.css" (gtk3Style variant);
    }
  ) windowControls.variants
  // lib.mapAttrs' (
    scheme: variant:
    lib.nameValuePair "${panelThemeDir}/stylesheet-${scheme}.css" {
      source = panelStylesheet variant;
    }
  ) windowControls.variants
  // lib.listToAttrs (
    map (
      variant:
      lib.nameValuePair "themes/${shellName variant}/gnome-shell" {
        source = shellTheme variant;
      }
    ) (lib.attrValues windowControls.variants)
  );
}
