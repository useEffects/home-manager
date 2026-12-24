{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../../../appearance/firefox-policies.nix { inherit pkgs; }) policies stylusId;
  firefox = config.programs.firefox;
  profilesPath =
    if lib.hasPrefix "/" firefox.profilesPath then
      firefox.profilesPath
    else
      "${config.home.homeDirectory}/${firefox.profilesPath}";
  profilePath = "${profilesPath}/${firefox.profiles.default.path}";
  githubUserstyle = pkgs.fetchurl {
    name = "catppuccin-github.user.css";
    url = "https://raw.githubusercontent.com/catppuccin/userstyles/e60d1fc2afd0f8e28598f06f6df9c8458fbbfbe5/styles/github/catppuccin.user.less";
    hash = "sha256-jqPDityRV45MlKuklHCIHpAoclec9vygw1Ibmt6xu8I=";
  };
  userstyleLibrary = pkgs.fetchurl {
    url = "https://userstyles.catppuccin.com/lib/std/v1.less";
    hash = "sha256-XK9Oqan7Kz81DNyE3+ryl5sPi/OpvV+EkgL7WuLoGfM=";
  };
  githubStylusSeed =
    pkgs.runCommandLocal "catppuccin-stylus-storage.json"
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

        python3 - > "$out" <<'PY'
        import json
        from pathlib import Path
        import uuid

        import tinycss2

        scope_names = {"domain": "domains", "regexp": "regexps", "url": "urls", "url-prefix": "urlPrefixes"}
        sections = []
        stylesheet = tinycss2.parse_stylesheet(
            Path("github.css").read_text(encoding="utf-8"), skip_comments=True, skip_whitespace=True
        )
        for rule in stylesheet:
            if rule.type != "at-rule" or rule.lower_at_keyword != "-moz-document" or rule.content is None:
                raise SystemExit(f"Expected a site-scoped rule at line {rule.source_line}")
            section = {"code": tinycss2.serialize(rule.content)}
            for token in rule.prelude:
                if token.type in {"whitespace", "comment"} or (token.type == "literal" and token.value == ","):
                    continue
                if token.type != "function" or token.lower_name not in scope_names:
                    raise SystemExit(f"Unsupported style scope at line {token.source_line}")
                args = [arg for arg in token.arguments if arg.type not in {"whitespace", "comment"}]
                if len(args) != 1 or args[0].type != "string":
                    raise SystemExit(f"Expected a string for {token.lower_name} at line {token.source_line}")
                section.setdefault(scope_names[token.lower_name], []).append(args[0].value)
            if len(section) == 1:
                raise SystemExit(f"Empty style scope at line {rule.source_line}")
            sections.append(section)

        if not sections:
            raise SystemExit("No GitHub Catppuccin style sections were generated")
        homepage = "https://github.com/catppuccin/userstyles/tree/main/styles/github"
        sections[0]["code"] = f"/* Catppuccin GitHub userstyle (MIT): {homepage} */\n{sections[0]['code']}"
        print(json.dumps({
            "dbInChromeStorage": True,
            "style-1": {
                "id": 1,
                "_id": str(uuid.uuid5(uuid.NAMESPACE_URL, homepage)),
                "name": "GitHub Catppuccin",
                "url": homepage,
                "enabled": True,
                "sections": sections,
            },
        }))
        PY
      '';
  seedStylus = pkgs.writeShellScript "seed-catppuccin-stylus" ''
    set -eu
    profile="$1"
    storage="$profile/browser-extension-data/${stylusId}/storage.js"
    # Keep existing profiles on their current Stylus storage backend.
    if [[ -e "$profile/prefs.js" || -e "$profile/.parentlock" || -e "$storage" || -L "$storage" ]]; then
      exit 0
    fi
    ${lib.getExe' pkgs.coreutils "install"} -Dm600 -- ${githubStylusSeed} "$storage"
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
  home.activation.seedStylus = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${seedStylus} ${lib.escapeShellArg profilePath}
  '';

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
