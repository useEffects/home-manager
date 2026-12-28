{
  role,
  azureLab,
  edgeEndpoint,
  mayzeeLanAddress,
  publicKeys,
}:
let
  inherit (import ./layout.nix) azure wireguard;
  cidr = ip: "${ip}/32";
  endpoint = ip: port: "${ip}:${toString port}";
  peer = key: allowedIPs: {
    publicKey = publicKeys.${key} or "";
    inherit allowedIPs;
  };
  remote =
    key: allowedIPs: address: port:
    (peer key allowedIPs)
    // {
      endpoint = endpoint address port;
      persistentKeepalive = 25;
    };
  interface = ip: listenPort: mtu: peers: {
    address = [ (cidr ip) ];
    inherit listenPort mtu peers;
  };
  backhaul =
    ip:
    interface ip null 1380 [
      (remote "juniperApp" [ (if azureLab then "0.0.0.0/0" else cidr wireguard.edgeApp) ] (
        if azureLab then azure.linkEndpoint else edgeEndpoint
      ) wireguard.appPort)
    ];
in
{
  juniper = {
    wg-app = interface wireguard.edgeApp wireguard.appPort 1380 (
      [ (peer "mayzeeApp" [ (cidr wireguard.homeApp) ]) ]
      ++ (if azureLab then [ (peer "apriliaApp" [ (cidr wireguard.desktopEgress) ]) ] else [ ])
    );
    wg-edge-admin = interface wireguard.edgeAdmin wireguard.edgeAdminPort 1380 [
      (peer "operator" [ (cidr wireguard.edgeClient) ])
    ];
  };
  mayzee = {
    wg-app = backhaul wireguard.homeApp;
    wg-admin = interface wireguard.homeAdmin wireguard.homeAdminPort 1280 [
      (peer "operator" [ (cidr wireguard.homeClient) ])
      (peer "apriliaAdmin" [ (cidr wireguard.desktopAdmin) ])
    ];
  };
  aprilia = {
    wg-admin = interface wireguard.desktopAdmin null 1280 [
      (remote "mayzeeAdmin" [
        (cidr wireguard.homeAdmin)
        (cidr wireguard.homeClient)
      ] mayzeeLanAddress wireguard.homeAdminPort)
    ];
  }
  // (if azureLab then { wg-app = backhaul wireguard.desktopEgress; } else { });
}
.${role}
