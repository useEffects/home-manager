{ pkgs }:

let
  stylusId = "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}";
  addon = release: hash: {
    installation_mode = "normal_installed";
    private_browsing = true;
    install_url = "file://${
      pkgs.fetchurl {
        name = builtins.baseNameOf release;
        url = "https://addons.mozilla.org/firefox/downloads/file/${release}";
        inherit hash;
      }
    }";
  };
in
{
  inherit stylusId;
  policies.ExtensionSettings = {
    "FirefoxColor@mozilla.com" =
      addon "3643624/firefox_color-2.1.7.xpi" "sha256-t/sHtniPcjPdYiPngOGJtMe5VsJcQEk8KNcCBJMkkpI=";
    "uBlock0@raymondhill.net" =
      addon "5456990/ublock_origin-1.78.2.xpi" "sha256-jiq3pTJQs1QzGP5b+YxQFzMylrXSTWBwrdZxQoGNEP4=";
    ${stylusId} =
      addon "5439920/styl_us-2.4.20.xpi" "sha256-HNiO3kdc5UDNi7vqAn4agrAzhNTXYfjQP0ezPQzvYy8=";
  };
  policies.SearchEngines = {
    Default = "DuckDuckGo";
    DefaultPrivate = "DuckDuckGo";
  };
  # Firefox only applies a separate private engine when its feature gate is open.
  policies.Preferences."browser.search.separatePrivateDefault.featureGate" = {
    Value = true;
    Status = "user";
  };
}
