{ config, pkgs, ... }:
let
  families = import ../../appearance/font-settings.nix;
in
{
  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      serif = [ "Noto Serif" ];
      sansSerif = [ families.sans ];
      monospace = [ families.mono ];
    };
  };
  home.packages = with pkgs; [
    inter
    nerd-fonts.caskaydia-cove
    noto-fonts
  ];
  home.file = {
    "${config.xdg.configHome}/fontconfig/fonts.conf".source = ./. + "/conf.xml";
  };
}
