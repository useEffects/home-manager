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
  selected = colors flavor;
  families = import ../../appearance/font-settings.nix;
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

  shellName = variant: "${(gtkTheme variant).name}-shell";
  shellTheme =
    variant:
    let
      theme = gtkTheme variant;
      p = colors variant;
      upstream = "${theme.package}/share/themes/${theme.name}/gnome-shell";
    in
    pkgs.runCommandLocal (shellName variant) { } ''
      mkdir -p "$out"
      ln -s ${upstream}/assets "$out/assets"
      cat ${upstream}/gnome-shell.css > "$out/gnome-shell.css"
      cat >> "$out/gnome-shell.css" <<'EOF'

      #panel, #panel:overview, #panel .panel-button {
        background-color: ${p.mantle};
        color: ${p.text};
      }

      .quick-settings, .search-section-content, .window-caption {
        background-color: ${p.base};
        color: ${p.text};
      }

      .quick-settings .quick-toggle,
      .search-entry, #searchResults .overview-tile, .list-search-result {
        background-color: ${p.surface0};
        color: ${p.text};
      }

      .quick-settings .quick-toggle:hover, .list-search-result:hover,
      #searchResults .overview-tile:hover, #searchResults .overview-tile:focus,
      .list-search-result:focus, #panel .panel-button:hover {
        background-color: ${p.surface1};
        color: ${p.text};
      }

      .quick-settings .quick-toggle:checked,
      .quick-settings .quick-toggle:checked:hover {
        background-color: ${p.${accent}};
        color: ${(colors "mocha").crust};
      }
      EOF
    '';
in
{
  gtk = {
    enable = true;
    colorScheme = if flavor == "latte" then "light" else "dark";
    font = {
      name = families.sans;
      package = pkgs.inter;
      size = 11;
    };
    theme = gtkTheme flavor;
    gtk4 = {
      theme = config.gtk.theme;
      extraCss = ''
        :root {
          --window-bg-color: ${selected.base};
          --window-fg-color: ${selected.text};
          --view-bg-color: ${selected.base};
          --view-fg-color: ${selected.text};
          --headerbar-bg-color: ${selected.mantle};
          --headerbar-fg-color: ${selected.text};
          --popover-bg-color: ${selected.surface0};
          --popover-fg-color: ${selected.text};
          --sidebar-bg-color: ${selected.mantle};
          --sidebar-fg-color: ${selected.text};
          --card-bg-color: ${selected.surface0};
          --card-fg-color: ${selected.text};
          --accent-bg-color: ${selected.${accent}};
          --accent-fg-color: ${(colors "mocha").crust};
        }
      '';
    };
  };

  # User Themes resolves the selected CSS as soon as dconf changes.
  home.activation.gnomeThemeFilesLinked =
    lib.hm.dag.entryBetween [ "dconfSettings" ] [ "linkGeneration" ]
      "";
  dconf.settings."org/gnome/shell/extensions/user-theme".name = shellName flavor;
  xdg.dataFile = lib.listToAttrs (
    map
      (
        variant:
        lib.nameValuePair "themes/${shellName variant}/gnome-shell" {
          source = shellTheme variant;
        }
      )
      [
        "mocha"
        "latte"
      ]
  );
}
