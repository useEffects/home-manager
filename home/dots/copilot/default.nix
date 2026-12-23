{
  home.file.".copilot/mcp-config.json".text = builtins.toJSON {
    mcpServers.whatsapp_business_tools = {
      type = "http";
      url = "https://mcp.facebook.com/whatsapp_business_tools";
      tools = [ "*" ];
    };
  };
}
