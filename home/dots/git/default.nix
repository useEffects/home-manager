{ ... }:

{
  programs.git = {
    enable = true;
    settings.pull.rebase = false;
  };
}
