{
  lib,
  pkgs,
  legacyPkgs,
  ...
}:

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
    activation.pruneGenerations = lib.hm.dag.entryAfter [ "linkGeneration" "installPackages" ] ''
      if [[ "$genProfilePath" -ef "$newGenPath" ]]; then
        run nix-env --profile "$genProfilePath" --delete-generations +4
      fi
    '';
  };

  programs.home-manager.enable = true;
}
