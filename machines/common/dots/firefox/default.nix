{ lib, ... }:

let
  themeId = "{7c7590e7-36ec-471d-999e-29bc7d528b18}";
in
{
  programs.firefox = {
    enable = true;
    configPath = lib.mkDefault ".mozilla/firefox";
    # Browser-wide policies keep existing Firefox profiles and their data intact.
    policies = {
      ExtensionSettings.${themeId} = {
        installation_mode = "normal_installed";
        install_url = "https://addons.mozilla.org/firefox/downloads/file/3954397/catppuccin_mocha_pink-2.0.xpi";
      };
      Preferences."extensions.activeThemeID" = {
        Value = themeId;
        Status = "default";
      };
    };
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
