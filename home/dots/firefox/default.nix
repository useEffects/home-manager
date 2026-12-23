{
  config,
  lib,
  pkgs,
  ...
}:

let
  policies = import ../../../appearance/firefox-policies.nix { inherit pkgs; };
  windowControls = import ../../../appearance/window-controls.nix;
  palette = lib.importJSON "${config.catppuccin.sources.palette}/palette.json";
  titlebarButtons =
    scheme: flavor:
    let
      classes = {
        close = ".titlebar-close";
        minimize = ".titlebar-min";
        maximize = ":is(.titlebar-max, .titlebar-restore)";
      };
    in
    ''
      @media (prefers-color-scheme: ${scheme}) and (forced-colors: none) {
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (control: hue: ''
            .titlebar-button${classes.${control}} > .toolbarbutton-icon {
              background-color: ${palette.${flavor}.colors.${hue}.hex} !important;
              stroke: ${palette.mocha.colors.crust.hex} !important;
            }
          '') windowControls.colors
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
      userChrome = titlebarButtons "dark" "mocha" + titlebarButtons "light" "latte";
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
