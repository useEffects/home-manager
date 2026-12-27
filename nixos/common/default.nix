{
  config,
  lib,
  pkgs,
  ...
}:

let
  families = import ../../appearance/font-settings.nix;
  generationLimit = 4;
  systemProfile = "/nix/var/nix/profiles/system";
  pruneGenerations = "${lib.getExe' config.nix.package "nix-env"} --profile ${systemProfile} --delete-generations +${toString generationLimit}";
  greeterTheme = import ./gdm-theme.nix {
    inherit pkgs;
    inherit (config.catppuccin) flavor accent;
    inherit (config.catppuccin.sources) palette;
  };
in
{
  imports = [
    ../../appearance
    ./gtk.nix
    ./theme-switcher.nix
  ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
  };
  boot.loader.systemd-boot.configurationLimit = generationLimit;
  system.activationScripts.pruneGenerations = ''
    if [ "$systemConfig" -ef ${systemProfile} ]; then
      ${pruneGenerations}
    fi
  '';
  systemd.services.nix-gc.serviceConfig.ExecStartPre = pruneGenerations;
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
    tailscale = {
      enable = true;
      disableUpstreamLogging = true;
    };
  };

  programs.zsh.enable = true;
  programs.firefox = {
    enable = true;
    inherit (import ../../appearance/firefox-policies.nix { inherit pkgs; }) policies;
  };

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

}
