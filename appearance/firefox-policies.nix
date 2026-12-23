let
  addon = slug: {
    installation_mode = "normal_installed";
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
  };
in
{
  ExtensionSettings = {
    "FirefoxColor@mozilla.com" = addon "firefox-color";
    "uBlock0@raymondhill.net" = addon "ublock-origin";
    "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}" = addon "styl-us";
  };
}
