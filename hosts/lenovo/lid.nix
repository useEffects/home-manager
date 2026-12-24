{ config, pkgs, ... }:

let
  powerDaemon = pkgs.gnome-settings-daemon.overrideAttrs (previous: {
    patches = (previous.patches or [ ]) ++ [ ./gnome-power-ac-lid.patch ];
  });
in
{
  services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";
  # NixOS reloads logind rather than restarting it when its unit changes.
  systemd.services.systemd-logind.restartTriggers = [
    config.environment.etc."systemd/logind.conf".source
  ];

  systemd.user.services."org.gnome.SettingsDaemon.Power" = {
    overrideStrategy = "asDropin";
    serviceConfig.ExecStart = [
      ""
      "${powerDaemon}/libexec/gsd-power"
    ];
  };
}
