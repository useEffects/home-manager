{
  config,
  lib,
  pkgs,
  ...
}:

let
  dircolors = pkgs.runCommandLocal "zsh-dircolors" { } ''
    TERM=xterm ${lib.getExe' pkgs.coreutils "dircolors"} -b > "$out"
  '';
in
{
  catppuccin.zsh-syntax-highlighting.enable = true;
  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;
    envExtra = ''
      # Home Manager owns this shell's prompt and completion initialization.
      NOSYSZSHRC=1
    '';
    enableCompletion = true;
    completionInit = ''
      # Keep the normal security audit, but do it when completion is first needed.
      autoload -Uz compinit
      typeset -a _hm_compdef_counts=() _hm_compdef_args=()
      compdef() {
        # Kitty registers its completions in precmd, before Starship renders.
        _hm_compdef_counts+=("$#")
        _hm_compdef_args+=("$@")
      }
      _hm_first_completion() {
        local widget=$WIDGET argc
        compinit || return
        for argc in "''${_hm_compdef_counts[@]}"; do
          compdef "''${(@)_hm_compdef_args[1,argc]}"
          shift "$argc" _hm_compdef_args
        done
        unset _hm_compdef_counts _hm_compdef_args
        zle -- "$widget" "$@"
      }
      for _hm_widget in complete-word delete-char-or-list expand-or-complete \
        expand-or-complete-prefix list-choices menu-complete \
        menu-expand-or-complete reverse-menu-complete; do
        zle -N "$_hm_widget" _hm_first_completion
      done
      unset _hm_widget
    '';
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    shellAliases = {
      l = "ls -alh";
      ll = "ls -l";
      ls = "ls --color=tty";
    };
    history = {
      size = 10000;
      path = "${config.xdg.dataHome}/zsh/history";
    };
    initContent = ''
      [[ ! -r /etc/zinputrc ]] || source /etc/zinputrc
      [[ ! -r /etc/zshrc.local ]] || source /etc/zshrc.local
      if [[ "$TERM" == dumb ]]; then
        unsetopt zle prompt_cr prompt_subst
        unset RPROMPT
        PROMPT='$ '
      elif [[ -z "''${LS_COLORS+x}" ]]; then
        source ${dircolors}
      fi
      if [[ -n "''${VTE_VERSION:-}" ]]; then
        source ${pkgs.vte}/etc/profile.d/vte.sh
      fi
      bindkey '^[[1;5D' backward-word
      bindkey '^[[1;5C' forward-word
    '';
  };
}
