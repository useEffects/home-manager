{ config, pkgs, ... }:
{
  fonts = {
    fontconfig.enable = true;
  };
  home.packages = with pkgs; [
    nerd-fonts.caskaydia-cove
    noto-fonts
  ];
  home.file = {
    "${config.xdg.configHome}/fontconfig/fonts.conf".source = ./. + "/conf.xml";
  };
}
