{ pkgs }:

let
  design = import ../../appearance/design.nix;
  header = pkgs.replaceVars ./officeapptab.h (
    builtins.mapAttrs (_: toString) (
      {
        inherit (design) hairline;
        inherit (design.appTab) radius;
      }
      // design.appTab.shadow
    )
  );
  installHeader = "\ncp ${header} kstyle/officeapptab.h\n";
in
{
  inherit installHeader;

  breeze5 =
    breeze:
    breeze.overrideAttrs (old: {
      outputs = [ "out" ];
      separateDebugInfo = false;
      patches = (old.patches or [ ]) ++ [ ./breeze5-tabs.patch ];
      postPatch = (old.postPatch or "") + installHeader;
      cmakeFlags = (old.cmakeFlags or [ ]) ++ [
        "-DBUILD_QT6=OFF"
        "-DBUILD_CURSOR=OFF"
      ];
      installPhase = ''
        runHook preInstall
        install -Dm755 bin/breeze5.so "$out/${pkgs.libsForQt5.qtbase.qtPluginPrefix}/styles/breeze5.so"
        runHook postInstall
      '';
      postInstall = "";
    });
}
