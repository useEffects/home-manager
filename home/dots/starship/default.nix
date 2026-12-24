{
  config,
  lib,
  pkgs,
  ...
}:

let
  starship = config.programs.starship;
  zshInit = pkgs.runCommandLocal "starship-init.zsh" { } ''
    ${lib.getExe starship.package} init zsh > "$out"
  '';
in
{
  catppuccin.starship.enable = true;
  programs.starship = {
    enable = true;
    enableZshIntegration = false;
    settings = builtins.fromTOML (builtins.readFile ./starship.toml);
  };

  programs.zsh.initContent = lib.mkOrder 1100 ''
    if [[ "$TERM" != dumb && "$TERM" != linux ]]; then
      source ${zshInit}
      ${lib.optionalString ((starship.settings.right_format or "") == "") "unset RPROMPT"}
    fi
  '';
}
