# The server's names and addresses.
let
  label = "homelab-may";
  identityLabel = "${label}-id";
in
{
  inherit label identityLabel;

  # Devices reach Headscale here before they are in the tailnet, so this name
  # always leads to the public address.
  loginServer = "${label}.centralindia.cloudapp.azure.com";

  publicIpv4 = "104.211.95.97";

  # The web apps. Public DNS knows this name only so that it can get a
  # certificate; devices in the tailnet are sent to the address below.
  domain = "${label}.trafficmanager.net";

  # Cookies are shared across ports, so the identity provider has its own name.
  identityDomain = "${identityLabel}.trafficmanager.net";
  identityPort = 8443;

  # The first address Headscale hands out. The server joins before any device.
  ipv4 = "100.64.0.1";
}
