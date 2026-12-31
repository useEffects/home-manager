{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.catppuccin) accent flavor sources;
  inherit (import ../../../appearance/window-controls.nix) variants;
  palette = lib.importJSON "${sources.palette}/palette.json";
  themes = lib.genAttrs (lib.attrValues variants) (
    variant:
    let
      theme = import ./theme.nix {
        inherit
          lib
          palette
          accent
          variant
          ;
      };
    in
    pkgs.writeText "${theme.id}.json" (builtins.toJSON theme)
  );
  selectTheme = pkgs.stdenv.mkDerivation {
    name = "onlyoffice-select-theme";
    src = ./select-theme.cpp;
    dontUnpack = true;
    dontWrapQtApps = true;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.qt5.qtbase ];
    buildPhase = ''
      runHook preBuild
      "$CXX" -fPIC -o select-theme "$src" $(pkg-config --cflags --libs Qt5Core)
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 select-theme "$out/bin/select-theme"
      runHook postInstall
    '';
  };
  onlyoffice = pkgs.onlyoffice-desktopeditors.override {
    buildFHSEnv =
      args:
      let
        stock = args.passthru.derivation;
        stockDrv = builtins.unsafeDiscardStringContext stock.drvPath;
        themed = stock.overrideAttrs (old: {
          nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.nodejs ];
          postInstall = (old.postInstall or "") + ''
            node ${./patch-interface.cjs} "$out/share/desktopeditors" ${lib.escapeShellArgs (lib.attrValues themes)}
          '';
        });
        launcher = pkgs.writeShellScript "onlyoffice-catppuccin" ''
          ${selectTheme}/bin/select-theme ${themed}/share/desktopeditors/uithemes/${themes.${flavor}.name} || exit "$?"
          exec ${args.runScript} "$@"
        '';
        installContext = builtins.getContext args.extraInstallCommands;
      in
      # The original FHS environment captures the unmodified inner derivation.
      assert builtins.hasAttr stockDrv installContext;
      pkgs.buildFHSEnv (
        args
        // {
          runScript = toString launcher;
          targetPkgs =
            p:
            let
              packages = args.targetPkgs p;
            in
            assert lib.count (package: package.drvPath == stock.drvPath) packages == 1;
            map (package: if package.drvPath == stock.drvPath then themed else package) packages;
          extraInstallCommands = builtins.appendContext (lib.replaceStrings
            [ (builtins.unsafeDiscardStringContext "${stock}") ]
            [ "${themed}" ]
            (builtins.unsafeDiscardStringContext args.extraInstallCommands)
          ) (removeAttrs installContext [ stockDrv ]);
          passthru = args.passthru // {
            derivation = themed;
          };
        }
      );
  };
in
{
  home.packages = [ onlyoffice ];
}
