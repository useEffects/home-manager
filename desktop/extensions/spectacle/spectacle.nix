{ pkgs, ... }:

let
  inherit (pkgs.kdePackages) spectacle;
in
{
  environment.plasma6.excludePackages = [ spectacle ];
  environment.systemPackages = [
    (spectacle.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./spectacle-lazy-export.patch ];
    }))
  ];
}
