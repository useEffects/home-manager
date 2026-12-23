{ pkgs, legacyPkgs, ... }:

let
  packagesList = import ./packages.nix { inherit pkgs legacyPkgs; };
in

{

  imports = [
    ./dots
    ./fonts
  ];

  nixpkgs.config.allowUnfree = true;

  home = {
    stateVersion = "24.05"; # Please read the comment before changing.
    packages = packagesList;
    file.".copilot/mcp-config.json".text = builtins.toJSON {
      mcpServers.whatsapp_business_tools = {
        type = "http";
        url = "https://mcp.facebook.com/whatsapp_business_tools";
        tools = [ "*" ];
      };
    };
  };

  programs.home-manager.enable = true;
}
