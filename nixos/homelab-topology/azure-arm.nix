let
  inherit (import ./layout.nix) azure services wireguard;
  networkApi = "2024-05-01";
  computeApi = "2024-11-01";
  location = "[resourceGroup().location]";
  subnet = "hosts";
  resourceId =
    type: names:
    "resourceId('${type}', ${builtins.concatStringsSep ", " (map (name: "'${name}'") names)})";
  id = type: names: "[${resourceId type names}]";
  networkId = type: name: id "Microsoft.Network/${type}" [ name ];
  subnetId =
    vnet:
    id "Microsoft.Network/virtualNetworks/subnets" [
      vnet
      subnet
    ];
  lbName = "juniper-wireguard";
  frontendId = id "Microsoft.Network/loadBalancers/frontendIPConfigurations" [
    lbName
    "private"
  ];
  poolId = id "Microsoft.Network/loadBalancers/backendAddressPools" [
    lbName
    "juniper"
  ];
  probeId = id "Microsoft.Network/loadBalancers/probes" [
    lbName
    "juniper"
  ];
  linkName = "juniper-wireguard-link";
  publicIp = "juniper-public";
  publicIpRef = "reference(${
    resourceId "Microsoft.Network/publicIPAddresses" [ publicIp ]
  }, '${networkApi}')";
  publicIpId = networkId "publicIPAddresses" publicIp;
  edgeVnet = "juniper-edge";
  homeVnet = "home-private";
  roleNames = [
    "juniper"
    "mayzee"
    "aprilia"
  ];
  machines = {
    juniper = {
      vnet = edgeVnet;
      sku = "Standard_B2als_v2";
      address = azure.juniper;
      rules = [
        (allow "public-https" 100 "Tcp" "*" [
          80
          443
        ])
        (allow "public-wireguard-admin" 110 "Udp" "*" [
          wireguard.homeAdminPort
          wireguard.edgeAdminPort
        ])
        (allow "public-camera" 120 "Udp" "*" [ services.cameraMedia ])
        (allow "private-wireguard" 130 "Udp" azure.linkNat [ wireguard.appPort ])
        (allow "azure-health-probe" 140 "Tcp" "AzureLoadBalancer" [ azure.linkProbe ])
      ];
    };
    mayzee = {
      vnet = homeVnet;
      sku = "Standard_B4als_v2";
      address = azure.mayzee;
      rules = [
        (allow "aprilia-lease" 100 "Tcp" azure.aprilia [
          services.immichLease
          53
        ])
        (allow "aprilia-admin" 110 "Udp" azure.aprilia [
          wireguard.homeAdminPort
          53
        ])
      ];
    };
    aprilia = {
      vnet = homeVnet;
      sku = "Standard_B4as_v2";
      address = azure.aprilia;
      rules = [
        (allow "mayzee-inference-and-lan-fixtures" 100 "Tcp" azure.mayzee [
          services.immichMl
          9090
        ])
      ];
    };
  };
  network =
    type: name: extra:
    {
      type = "Microsoft.Network/${type}";
      apiVersion = networkApi;
      inherit name location;
    }
    // extra;
  rule = name: priority: protocol: source: access: ports: {
    inherit name;
    properties = {
      inherit priority protocol access;
      direction = "Inbound";
      sourceAddressPrefix = source;
      sourcePortRange = "*";
      destinationAddressPrefix = "*";
    }
    // (
      if builtins.length ports == 1 then
        { destinationPortRange = toString (builtins.head ports); }
      else
        { destinationPortRanges = map toString ports; }
    );
  };
  allow =
    name: priority: protocol: source: ports:
    rule name priority protocol source "Allow" ports;
  vnet =
    name: address: edge:
    network "virtualNetworks" name {
      properties = {
        addressSpace.addressPrefixes = [ address ];
        subnets = [
          {
            name = subnet;
            properties = {
              addressPrefix = address;
              defaultOutboundAccess = false;
            }
            // (
              if edge then
                {
                  privateLinkServiceNetworkPolicies = "Disabled";
                }
              else
                {
                  privateEndpointNetworkPolicies = "Disabled";
                }
            );
          }
        ];
      };
    };
  nsg =
    name: machine:
    network "networkSecurityGroups" "${name}-nsg" {
      properties.securityRules = machine.rules ++ [
        (rule "deny-other-inbound" 200 "*" "*" "Deny" [ "*" ])
      ];
    };
  nic =
    name: machine:
    let
      edge = name == "juniper";
      nsgId = networkId "networkSecurityGroups" "${name}-nsg";
    in
    network "networkInterfaces" "${name}-nic" {
      dependsOn = [
        nsgId
        (networkId "virtualNetworks" machine.vnet)
      ]
      ++ (
        if edge then
          [
            publicIpId
            (networkId "loadBalancers" lbName)
          ]
        else
          [ ]
      );
      properties = {
        networkSecurityGroup.id = nsgId;
        ipConfigurations = [
          {
            name = "primary";
            properties = {
              primary = true;
              privateIPAllocationMethod = "Static";
              privateIPAddress = machine.address;
              subnet.id = subnetId machine.vnet;
            }
            // (
              if edge then
                {
                  publicIPAddress.id = publicIpId;
                  loadBalancerBackendAddressPools = [ { id = poolId; } ];
                }
              else
                { }
            );
          }
        ];
      };
    };
  vm =
    name:
    let
      diskParameter = "parameters('${name}DiskId')";
      nicId = networkId "networkInterfaces" "${name}-nic";
    in
    {
      type = "Microsoft.Compute/virtualMachines";
      apiVersion = computeApi;
      inherit name location;
      condition = "[not(empty(${diskParameter}))]";
      dependsOn = [ nicId ];
      properties = {
        hardwareProfile.vmSize = "[parameters('${name}Size')]";
        diagnosticsProfile.bootDiagnostics.enabled = true;
        networkProfile.networkInterfaces = [ { id = nicId; } ];
        storageProfile = {
          diskControllerType = "SCSI";
          osDisk = {
            name = "[last(split(${diskParameter}, '/'))]";
            createOption = "Attach";
            deleteOption = "Detach";
            osType = "Linux";
            managedDisk.id = "[${diskParameter}]";
          };
        };
      };
    };
  shutdown = name: {
    type = "Microsoft.DevTestLab/schedules";
    apiVersion = "2018-09-15";
    name = "shutdown-computevm-${name}";
    inherit location;
    condition = "[not(empty(parameters('${name}DiskId')))]";
    dependsOn = [ (id "Microsoft.Compute/virtualMachines" [ name ]) ];
    properties = {
      status = "Enabled";
      taskType = "ComputeVmShutdownTask";
      timeZoneId = "UTC";
      dailyRecurrence.time = "[parameters('shutdownUtc')]";
      notificationSettings.status = "Disabled";
      targetResourceId = id "Microsoft.Compute/virtualMachines" [ name ];
    };
  };
in
{
  "$schema" = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#";
  contentVersion = "1.0.0.0";
  parameters = {
    shutdownUtc = {
      type = "string";
      minLength = 4;
      maxLength = 4;
      metadata.description = "Daily deallocation in HHMM UTC; set it before starting the paid rehearsal.";
    };
  }
  // builtins.listToAttrs (
    builtins.concatMap (name: [
      {
        name = "${name}DiskId";
        value = {
          type = "string";
          defaultValue = "";
          metadata.description = "Optional specialized Gen2 NixOS OS disk ID. Empty reserves only networking.";
        };
      }
      {
        name = "${name}Size";
        value = {
          type = "string";
          defaultValue = machines.${name}.sku;
        };
      }
    ]) roleNames
  );
  resources = [
    (vnet edgeVnet azure.edgeCidr true)
    (vnet homeVnet azure.homeCidr false)
    (network "publicIPAddresses" publicIp {
      sku.name = "Standard";
      properties = {
        publicIPAllocationMethod = "Static";
        publicIPAddressVersion = "IPv4";
        dnsSettings.domainNameLabel = "[concat('juniper-', uniqueString(resourceGroup().id))]";
      };
    })
    (network "loadBalancers" lbName {
      sku.name = "Standard";
      dependsOn = [ (networkId "virtualNetworks" edgeVnet) ];
      properties = {
        frontendIPConfigurations = [
          {
            name = "private";
            properties = {
              privateIPAddress = azure.linkFrontend;
              privateIPAllocationMethod = "Static";
              subnet.id = subnetId edgeVnet;
            };
          }
        ];
        backendAddressPools = [ { name = "juniper"; } ];
        probes = [
          {
            name = "juniper";
            properties = {
              protocol = "Tcp";
              port = azure.linkProbe;
              intervalInSeconds = 5;
              numberOfProbes = 2;
            };
          }
        ];
        loadBalancingRules = [
          {
            name = "wireguard";
            properties = {
              protocol = "Udp";
              frontendPort = wireguard.appPort;
              backendPort = wireguard.appPort;
              frontendIPConfiguration.id = frontendId;
              backendAddressPool.id = poolId;
              probe.id = probeId;
              disableOutboundSnat = true;
            };
          }
        ];
      };
    })
    (network "privateLinkServices" linkName {
      dependsOn = [ (networkId "loadBalancers" lbName) ];
      properties = {
        enableProxyProtocol = false;
        loadBalancerFrontendIpConfigurations = [ { id = frontendId; } ];
        ipConfigurations = [
          {
            name = "wireguard";
            properties = {
              primary = true;
              privateIPAddress = azure.linkNat;
              privateIPAllocationMethod = "Static";
              privateIPAddressVersion = "IPv4";
              subnet.id = subnetId edgeVnet;
            };
          }
        ];
        visibility.subscriptions = [ "[subscription().subscriptionId]" ];
        autoApproval.subscriptions = [ "[subscription().subscriptionId]" ];
      };
    })
    (network "privateEndpoints" "home-wireguard" {
      dependsOn = [
        (networkId "virtualNetworks" homeVnet)
        (networkId "privateLinkServices" linkName)
      ];
      properties = {
        subnet.id = subnetId homeVnet;
        privateLinkServiceConnections = [
          {
            name = "wireguard";
            properties.privateLinkServiceId = networkId "privateLinkServices" linkName;
          }
        ];
        ipConfigurations = [
          {
            name = "wireguard";
            properties.privateIPAddress = azure.linkEndpoint;
          }
        ];
      };
    })
  ]
  ++ builtins.concatMap (name: [
    (nsg name machines.${name})
    (nic name machines.${name})
    (vm name)
    (shutdown name)
  ]) roleNames;
  outputs = {
    publicIpv4 = {
      type = "string";
      value = "[${publicIpRef}.ipAddress]";
    };
    publicDns = {
      type = "string";
      value = "[${publicIpRef}.dnsSettings.fqdn]";
    };
    privateWireGuard = {
      type = "string";
      value = azure.linkEndpoint;
    };
  };
}
