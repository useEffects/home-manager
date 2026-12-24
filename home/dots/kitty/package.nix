{
  lib,
  pkgs,
  windowControls,
  windowStyle,
}:

let
  stock = pkgs.kitty;
  rgb = lib.removePrefix "#";
  rendererColors = lib.concatMapAttrs (
    scheme: variant:
    let
      style = windowStyle variant;
    in
    {
      "${scheme}Frame" = rgb style.frame;
      "${scheme}Foreground" = rgb style.foreground;
    }
    // lib.mapAttrs' (
      button: color: lib.nameValuePair "${scheme}${lib.toSentenceCase button}" (rgb color)
    ) style.buttons
  ) windowControls.variants;

  renderer = pkgs.stdenv.mkDerivation {
    pname = "kitty-catppuccin-wayland";
    inherit (stock) version src;
    patches = [
      (pkgs.replaceVars ./wayland-traffic-lights.patch (
        rendererColors
        // {
          inherit (windowControls.geometry) diameter pitch;
          hoverShade = toString windowControls.shade.hover;
          pressedShade = toString windowControls.shade.pressed;
        }
      ))
    ];
    nativeBuildInputs = with pkgs; [
      pkg-config
      python3
      wayland-scanner
    ];
    buildInputs = with pkgs; [
      dbus
      libxkbcommon
      wayland
      wayland-protocols
    ];
    hardeningDisable = [ "fortify3" ];
    postPatch = ''
      substituteInPlace setup.py \
        --replace-fail 'num_workers = max(2, os.cpu_count() or 1)' 'num_workers = 1'
    '';
    buildPhase = ''
      runHook preBuild
      python3 - <<'PY'
      import setup

      base = setup.init_env(
          native_optimizations=False,
          egl_library="${lib.getLib pkgs.libGL}/lib/libEGL.so.1",
      )
      wayland = setup.glfw_init_env(
          base, setup.pkg_config, setup.pkg_version, setup.at_least_version,
          setup.test_compile, "wayland",
      )
      setup.build_wayland_protocols(wayland, setup.parallel_run, setup.emphasis, setup.newer, "glfw")
      with setup.CompilationDatabase() as database:
          setup.compile_c_extension(
              wayland, "kitty/glfw-wayland", database,
              ["glfw/" + name for name in wayland.sources],
              ["glfw/" + name for name in wayland.all_headers],
          )
          database.build_all()
      PY
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 kitty/glfw-wayland.so "$out/lib/glfw-wayland.so"
      runHook postInstall
    '';
  };
in
pkgs.symlinkJoin {
  name = "kitty-catppuccin-${stock.version}";
  inherit (stock) version meta;
  paths = [ stock ];
  passthru = {
    inherit (stock) terminfo shell_integration kitten;
  };
  nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
  postBuild = ''
    # Keep upstream Kitty and kitten; only replace the Wayland renderer.
    rm "$out/lib/kitty/kitty/glfw-wayland.so" "$out/bin/kitty" "$out/bin/.kitty-wrapped"
    ln -s ${renderer}/lib/glfw-wayland.so "$out/lib/kitty/kitty/glfw-wayland.so"
    install -m755 ${stock}/bin/.kitty-wrapped "$out/bin/.kitty-wrapped"
    makeWrapper "$out/bin/.kitty-wrapped" "$out/bin/kitty" \
      --suffix PATH : "$out/bin:${
        lib.makeBinPath [
          pkgs.imagemagick
          pkgs.ncurses.dev
          pkgs.shader-slang
        ]
      }"
  '';
}
