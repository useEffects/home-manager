# The server's names and addresses.
let
  label = "homelab-may";
in
{
  inherit label;

  # Devices reach Headscale here before they are in the tailnet, so this name
  # always leads to the public address.
  loginServer = "${label}.centralindia.cloudapp.azure.com";

  publicIpv4 = "20.219.19.245";

  # The web apps. Public DNS knows this name only so that it can get a
  # certificate; devices in the tailnet are sent to the address below.
  domain = "${label}.trafficmanager.net";

  # The first address Headscale hands out. The server joins before any device.
  ipv4 = "100.64.0.1";
}
