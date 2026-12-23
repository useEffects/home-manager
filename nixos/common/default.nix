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

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nixpkgs.config.allowUnfree = true;
  networking.networkmanager.enable = true;
  security.rtkit.enable = true;

  time.timeZone = "Asia/Kolkata";
  i18n.defaultLocale = "en_GB.UTF-8";
  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS"
    "LC_IDENTIFICATION"
    "LC_MEASUREMENT"
    "LC_MONETARY"
    "LC_NAME"
    "LC_NUMERIC"
    "LC_PAPER"
    "LC_TELEPHONE"
    "LC_TIME"
  ] (_: "en_IN");

  services = {
    desktopManager.gnome.enable = true;
    displayManager.gdm.enable = true;
    xserver.xkb.layout = "us";
    printing.enable = true;
    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
  };

  programs.zsh.enable = true;
  programs.firefox.enable = true;

  environment.etc."firefox/policies/policies.json".text = lib.mkDefault (
    builtins.toJSON {
      policies = import ../../appearance/firefox-policies.nix { inherit pkgs; };
    }
  );

  catppuccin.tty.enable = true;
  systemd.user.services."org.gnome.Shell@gdm" = {
    overrideStrategy = "asDropin";
    environment.GNOME_SHELL_DATADIR = "${greeterTheme}/share/gnome-shell";
  };
  fonts = {
    packages = [
      pkgs.inter
      pkgs.nerd-fonts.caskaydia-cove
    ];
    fontconfig.defaultFonts = {
      sansSerif = [ families.sans ];
      monospace = [ families.mono ];
    };
  };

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
