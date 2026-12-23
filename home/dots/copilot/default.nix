{
  programs.github-copilot-cli = {
    enable = true;
    # Keep the existing CLI installation and let it still save other preferences.
    package = null;
    mutableSettings = true;
    settings = {
      beep = false;
      beepOnSchedule = false;
      theme = "default";
      transparentBackground = true;
    };
  };

  home.sessionVariables.COPILOT_TELEMETRY_DISABLED = "true";
  systemd.user.sessionVariables.COPILOT_TELEMETRY_DISABLED = "true";

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/ghapp" = "github-copilot-desktop.desktop";
      "x-scheme-handler/github-app" = "github-copilot-desktop.desktop";
    };
  };

  home.file.".copilot/mcp-config.json".text = builtins.toJSON {
    mcpServers.whatsapp_business_tools = {
      type = "http";
      url = "https://mcp.facebook.com/whatsapp_business_tools";
      tools = [ "*" ];
    };
  };
}
