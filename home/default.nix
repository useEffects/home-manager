{
  config,
  lib,
  pkgs,
  legacyPkgs,
  ...
}:

let
  packagesList = import ./packages.nix { inherit pkgs legacyPkgs; };
  generationLimit = 4;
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
        run nix-env --profile "$genProfilePath" --delete-generations +${toString generationLimit}

        # Standalone activation also copies home-manager-path into the legacy package profile.
        packageProfile="''${genProfilePath%/*}/profile"
        if [[ ${lib.escapeShellArg config.home.profileDirectory} -ef "$packageProfile" &&
              -r "$packageProfile/manifest.nix" ]]; then
          stale=$(HM_PACKAGE_PROFILE="$packageProfile" nix --extra-experimental-features nix-command \
            eval --impure --raw --expr 'import ${./redundant-package-generations.nix} {
              profile = builtins.getEnv "HM_PACKAGE_PROFILE";
              keep = ${toString generationLimit};
            }')
          if [[ -n "$stale" ]]; then
            read -ra generations <<< "$stale"
            run nix-env --profile "$packageProfile" --delete-generations "''${generations[@]}"
          fi
        fi
      fi
    '';
  };

  programs.home-manager.enable = true;
}
