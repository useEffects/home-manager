{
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
