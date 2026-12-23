{ config, legacyPkgs, ... }:
{
  home = {
    packages = [ legacyPkgs.neofetch ];
    file = {
      "${config.xdg.configHome}/neofetch/config.conf".source = ./. + "/config.conf";
    };
  };
}
