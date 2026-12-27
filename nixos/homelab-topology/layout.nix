{
  wireguard = {
    appPort = 51820;
    homeAdminPort = 51821;
    edgeAdminPort = 51822;
    edgeApp = "172.29.41.1";
    homeApp = "172.29.41.2";
    desktopEgress = "172.29.41.3";
    homeAdmin = "172.29.42.2";
    homeClient = "172.29.42.3";
    desktopAdmin = "172.29.42.4";
    edgeAdmin = "172.29.43.1";
    edgeClient = "172.29.43.2";
  };

  services = {
    webBackend = 8080;
    cameraMedia = 8189;
    recovery = 8000;
    immichMl = 3003;
    immichLease = 8090;
  };

  azure = {
    edgeCidr = "10.77.0.0/24";
    homeCidr = "10.76.0.0/24";
    juniper = "10.77.0.4";
    linkNat = "10.77.0.5";
    linkFrontend = "10.77.0.10";
    linkEndpoint = "10.76.0.10";
    linkProbe = 8180;
    mayzee = "10.76.0.4";
    aprilia = "10.76.0.5";
  };
}
