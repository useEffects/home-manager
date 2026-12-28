{ config, pkgs, ... }:

let
  inherit (config.catppuccin) accent flavor;
  jellyfinTheme = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "jellyfin";
    rev = "7a87501233b9cea2a7bf985a08e3cd237393c5e8";
    hash = "sha256-zfzcrSFzjEbzo5Awbnk29OE9r3G4hTC2ZgCbRHsbQHg=";
  };
  jellyfinBranding = pkgs.concatText "branding.xml" [
    (pkgs.writeText "branding-start" "<BrandingOptions><CustomCss><![CDATA[\n")
    "${jellyfinTheme}/themes/theme.css"
    "${jellyfinTheme}/themes/catppuccin-${flavor}.css"
    (pkgs.writeText "branding-end" ''
      :root { --main-color: var(--${accent}); }
      ]]></CustomCss></BrandingOptions>
    '')
  ];
in
{
  catppuccin = {
    enable = true;
    autoEnable = false;
    flavor = "mocha";
    accent = "pink";
    gitea.enable = true;
  };

  services.navidrome.settings.DefaultTheme = "Catppuccin Mocha";

  systemd = {
    tmpfiles.settings."10-jellyfin-theme"."${config.services.jellyfin.configDir}/branding.xml"."L+".argument =
      "${jellyfinBranding}";
    services.jellyfin.restartTriggers = [ jellyfinBranding ];
  };
}
