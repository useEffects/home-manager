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
  stylusCatalog = import ./stylus-catalog.nix {
    inherit pkgs lib;
    inherit (windowControls) variants;
    inherit (config.catppuccin) accent;
    stylus = lib.removePrefix "file://" policies.ExtensionSettings.${stylusId}.install_url;
  };
  seedStylus = pkgs.writeShellScript "seed-catppuccin-stylus" ''
    set -eu
    profile="$1"
    storage="$profile/browser-extension-data/${stylusId}/storage.js"
    # Keep existing profiles on their current Stylus storage backend.
    if [[ -e "$profile/prefs.js" || -e "$profile/.parentlock" || -e "$storage" || -L "$storage" ]]; then
      exit 0
    fi
    ${lib.getExe' pkgs.coreutils "install"} -Dm600 -- ${stylusCatalog}/storage.json "$storage"
  '';
  windowControls = import ../../../appearance/window-controls.nix;
  palette = lib.importJSON "${config.catppuccin.sources.palette}/palette.json";
  windowStyle = windowControls.forVariant palette;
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
  xdg.dataFile."catppuccin/stylus-import.json".source = "${stylusCatalog}/import.json";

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
      userContent = import ./pages.nix {
        inherit lib palette;
        inherit (config.catppuccin) accent;
        inherit (windowControls) variants;
      };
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
