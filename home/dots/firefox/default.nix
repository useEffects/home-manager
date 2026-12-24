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
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (control: background: ''
            .titlebar-button${titlebarClasses.${control}} > .toolbarbutton-icon {
              background-color: ${background} !important;
              stroke: ${style.icon} !important;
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

  xdg = {
    dataFile."catppuccin/userstyles/github.user.css".source =
      pkgs.runCommandLocal "catppuccin-github-pink.user.css" { }
        ''
          substitute ${githubUserstyle} "$out" \
            --replace-fail '"pink:Pink", "mauve:Mauve*"' '"pink:Pink*", "mauve:Mauve"'
        '';
    mimeApps = {
      enable = true;
      defaultApplications = lib.genAttrs [
        "text/html"
        "application/xhtml+xml"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ] (_: "firefox.desktop");
    };
  };
}
