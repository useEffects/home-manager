{
  stdenv,
  cmake,
  extra-cmake-modules,
  kcolorscheme,
  kwin,
}:

let
  design = import ../../../appearance/design.nix;
in
stdenv.mkDerivation {
  pname = "catppuccin-plasma-focus-outline";
  inherit (kwin) version;
  src = ./.;

  nativeBuildInputs = [
    cmake
    extra-cmake-modules
  ];
  buildInputs = [
    kwin
    kcolorscheme
  ];
  cmakeFlags = [ "-DHAIRLINE_PIXELS=${toString design.hairline}" ];
  dontWrapQtApps = true;
}
