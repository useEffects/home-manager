{
  config,
  lib,
  pkgs,
  ...
}:

let
  families = import ../../appearance/font-settings.nix;
  greeterTheme = import ./gdm-theme.nix {
    inherit pkgs;
    inherit (config.catppuccin) flavor accent;
    inherit (config.catppuccin.sources) palette;
  };
in
{
  imports = [ ../../appearance ];

  services = {
    desktopManager.gnome.enable = true;
    displayManager.gdm.enable = true;
  };

  programs.zsh.enable = true;
  users.users.april.shell = lib.mkForce pkgs.zsh;

  environment.etc."firefox/policies/policies.json".text = lib.mkDefault (
    builtins.toJSON {
      policies = import ../../appearance/firefox-policies.nix;
    }
  );

  catppuccin.tty.enable = true;
  systemd.user.services."org.gnome.Shell@gdm" = {
    overrideStrategy = "asDropin";
    environment.GNOME_SHELL_DATADIR = "${greeterTheme}/share/gnome-shell";
  };
  fonts.packages = [
    pkgs.inter
    pkgs.nerd-fonts.caskaydia-cove
  ];

  programs.dconf.profiles.gdm.databases = [
    {
      settings."org/gnome/desktop/interface" = {
        accent-color = config.catppuccin.accent;
        color-scheme = "prefer-dark";
        font-name = "${families.sans} 11";
        monospace-font-name = "${families.mono} 11";
      };
    }
  ];
}
