{
  config,
  lib,
  pkgs,
  ...
}:

let
  policies = import ../../../appearance/firefox-policies.nix { inherit pkgs; };
  githubUserstyle = pkgs.fetchurl {
    name = "catppuccin-github.user.css";
    url = "https://raw.githubusercontent.com/catppuccin/userstyles/e60d1fc2afd0f8e28598f06f6df9c8458fbbfbe5/styles/github/catppuccin.user.less";
    hash = "sha256-jqPDityRV45MlKuklHCIHpAoclec9vygw1Ibmt6xu8I=";
  };
  userstyleLibrary = pkgs.fetchurl {
    url = "https://userstyles.catppuccin.com/lib/std/v1.less";
    hash = "sha256-XK9Oqan7Kz81DNyE3+ryl5sPi/OpvV+EkgL7WuLoGfM=";
  };
  githubStyle =
    pkgs.runCommandLocal "catppuccin-github.css"
      {
        nativeBuildInputs = [
          pkgs.lessc
          (pkgs.python3.withPackages (ps: [ ps.tinycss2 ]))
        ];
      }
      ''
        {
          printf '@lightFlavor: %s;\n@darkFlavor: %s;\n@accentColor: %s;\n' \
            ${lib.escapeShellArg windowControls.variants.light} \
            ${lib.escapeShellArg windowControls.variants.dark} \
            ${lib.escapeShellArg config.catppuccin.accent}
          sed '1,/^==\/UserStyle== \*\/$/d' ${githubUserstyle}
        } > github.less
        substituteInPlace github.less \
          --replace-fail '@import "https://userstyles.catppuccin.com/lib/std/v1.less";' "$(cat ${userstyleLibrary})" \
          --replace-fail '"https:\/\/github\.com(?!(\/home$|\/features($|\/.*)|\/organizations\/plan)).*$"' \
            '"https://github[.]com/(?!home$|features($|/)|organizations/plan).*$"' \
          --replace-fail '"https:\/\/notebooks\.githubusercontent\.com\/view\/ipynb.*"' \
            '"https://notebooks[.]githubusercontent[.]com/view/ipynb.*"'
        lessc --no-color github.less github.css

        sed -n '1,/^==\/UserStyle== \*\/$/ { /^@\(preprocessor\|var\|updateURL\) /!p; }' ${githubUserstyle} > "$out"
        # Firefox loads userContent at user origin, where normal rules lose to page CSS.
        python3 - >> "$out" <<'PY'
        from pathlib import Path
        import tinycss2

        def promote(rules):
            for rule in rules:
                if rule.type == "error":
                    raise SystemExit(f"Invalid GitHub CSS at {rule.source_line}:{rule.source_column}: {rule.message}")
                if rule.type == "declaration":
                    rule.important = True
                elif rule.type == "qualified-rule" or (
                    rule.type == "at-rule" and rule.lower_at_keyword in {"-moz-document", "media", "supports", "layer"}
                    and rule.content is not None
                ):
                    children = tinycss2.parse_blocks_contents(rule.content)
                    promote(children)
                    rule.content = tinycss2.parse_component_value_list(tinycss2.serialize(children))

        stylesheet = tinycss2.parse_stylesheet(Path("github.css").read_text(encoding="utf-8"))
        promote(stylesheet)
        print(tinycss2.serialize(stylesheet))
        PY
      '';
  windowControls = import ../../../appearance/window-controls.nix;
  windowStyle = windowControls.forVariant (
    lib.importJSON "${config.catppuccin.sources.palette}/palette.json"
  );
  titlebarClasses = {
    close = ".titlebar-close";
    minimize = ".titlebar-min";
    maximize = ":is(.titlebar-max, .titlebar-restore)";
  };
  titlebarButtons =
    scheme: variant:
    let
      style = windowStyle variant;
    in
    ''
      @media (prefers-color-scheme: ${scheme}) and (forced-colors: none) {
        .titlebar-buttonbox {
          --titlebar-button-size: ${toString windowControls.geometry.pitch}px !important;
          --titlebar-button-spacing: 0px !important;
          --titlebar-button-end-spacing: 0px !important;
          margin-inline-end: ${toString (windowControls.geometry.gap / 2)}px;
        }

        .titlebar-button > .toolbarbutton-icon {
          background-image: none !important;
          clip-path: circle(${toString (windowControls.geometry.diameter / 2)}px);
        }

        .titlebar-button:hover > .toolbarbutton-icon { opacity: ${
          toString (1.0 - windowControls.shade.hover)
        }; }
        .titlebar-button:active > .toolbarbutton-icon { opacity: ${
          toString (1.0 - windowControls.shade.pressed)
        }; }

        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (control: background: ''
            .titlebar-button${titlebarClasses.${control}} > .toolbarbutton-icon {
              background-color: ${background} !important;
            }
          '') style.buttons
        )}
      }
    '';
in
{
  catppuccin.firefox = {
    enable = true;
    force = true;
  };
  programs.firefox = {
    enable = true;
    configPath = lib.mkDefault ".mozilla/firefox";
    profiles.default = {
      settings."toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      userChrome = lib.concatStrings (lib.mapAttrsToList titlebarButtons windowControls.variants);
      userContent = lib.mkBefore ''
        @import url("file://${githubStyle}");
      '';
    };
    inherit policies;
    package = pkgs.firefox.overrideAttrs (old: {
      # Firefox compares this literally to the executable in the default desktop entry.
      makeWrapperArgs = old.makeWrapperArgs ++ [
        "--set"
        "MOZ_APP_LAUNCHER"
        "${placeholder "out"}/bin/firefox"
      ];

      # System policies take precedence over packaged policies. Ship the signed
      # bundles in Firefox's distribution directory for Home Manager users too.
      buildCommand =
        old.buildCommand
        + lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            id: addon:
            "ln -s ${lib.escapeShellArg (lib.removePrefix "file://" addon.install_url)} \"$libDir/distribution/extensions/\"${lib.escapeShellArg "${id}.xpi"}"
          ) policies.ExtensionSettings
        )
        + "\n";
    });
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = lib.genAttrs [
      "text/html"
      "application/xhtml+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ] (_: "firefox.desktop");
  };
}
