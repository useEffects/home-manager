{ plasmaPkgs, ... }:

let
  spectacle = plasmaPkgs.kdePackages.spectacle.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./spectacle-lazy-export.patch ];
  });
in
{
  home.packages = [ spectacle ];
  systemd.user.packages = [ spectacle ];
}
