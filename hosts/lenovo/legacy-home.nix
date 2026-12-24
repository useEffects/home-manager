{ config, ... }:

{
  programs.firefox = {
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    profiles.default.path = "ucncyzgx.default";
  };
  # Apply the theme to the original account's profile without replacing its registry.
  home.file."${config.programs.firefox.configPath}/profiles.ini".enable = false;
}
