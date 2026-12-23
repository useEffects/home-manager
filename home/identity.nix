{ pkgs, ... }:

{
  programs.git.settings = {
    user = {
      email = "joel.sr1024@gmail.com";
      name = "useEffects";
    };
    credential = {
      helper = "${pkgs.git-credential-manager}/bin/git-credential-manager";
      credentialStore = "cache";
    };
  };
}
