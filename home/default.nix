{ pkgs, legacyPkgs, ... }:

let
  packagesList = import ./packages.nix { inherit pkgs legacyPkgs; };
in

{

  imports = [
    ../appearance
    ./dots
    ./fonts
    ./gnome
    ./identity.nix
  ];

  nixpkgs.config.allowUnfree = true;
  xdg.configFile."home-manager".source = ../.;

  home = {
    stateVersion = "24.05"; # Please read the comment before changing.
    packages = packagesList;
  };

  programs.home-manager.enable = true;
}
