{
  config,
  pkgs,
  ...
}:

let
  upstream = pkgs.fetchFromGitHub {
    owner = "dfrico";
    repo = "catppuccin-ranger";
    rev = "223f3e660679edfa7b5c8eddfe89402c09250b17";
    hash = "sha256-KLUyGSf61+mTMOzjYS0+OLwZNVOXpDQ5ucCOdPpWhXU=";
  };
  themes = pkgs.runCommandLocal "catppuccin-ranger" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    cp ${upstream}/*.py .
    python build.py
    mv output "$out"
  '';
  theme = "catppuccin_${config.catppuccin.flavor}";
in
{
  programs.ranger = {
    enable = true;
    settings.colorscheme = theme;
  };
  xdg.configFile."ranger/colorschemes/${theme}.py".source = "${themes}/${theme}.py";
}
