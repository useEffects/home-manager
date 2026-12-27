{ lib, pkgs, ... }:

let
  bindings = import ./bindings.nix { inherit lib; };
  vimrc = pkgs.writeText "shared-vimrc" bindings.vimrc;
in
{
  imports = [ ./astronvim.nix ];

  programs.vim = {
    enable = true;
    extraConfig = "source ${vimrc}";
  };
}
