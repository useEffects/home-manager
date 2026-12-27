{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ./address.nix)
    label
    loginServer
    domain
    identityLabel
    identityDomain
    ;
  inherit (import ../../users/may) username homeDirectory;
  inherit (config.networking) hostName;
  inherit (config.users.users.${username}.openssh.authorizedKeys) keys;

  location = "centralindia";
  networkApi = "2024-05-01";
  resourceId = type: name: "resourceId('${type}', '${name}')";
  id = resource: "[${resourceId resource.type resource.name}]";

  appPorts = lib.subtractLists [ 22 53 443 ] config.networking.firewall.allowedTCPPorts;
  mediaPorts = lib.intersectLists [ 8189 ] config.networking.firewall.allowedUDPPorts;

  ingress = name: priority: protocol: ports: sourceAddressPrefix: {
    inherit name;
    properties = {
      inherit priority protocol sourceAddressPrefix;
      direction = "Inbound";
      access = "Allow";
      sourcePortRange = "*";
      destinationAddressPrefix = "*";
      destinationPortRanges = map toString ports;
    };
  };

  nsg = {
    inherit location;
    type = "Microsoft.Network/networkSecurityGroups";
    apiVersion = networkApi;
    name = "${hostName}-nsg";
    # Updating the inline list replaces it even in Incremental deployment mode.
    properties.securityRules = "[concat(variables('publicRules'), if(parameters('publicApps'), variables('appRules'), json('[]')))]";
  };

  subnet = "default";
  vnet = {
    inherit location;
    type = "Microsoft.Network/virtualNetworks";
    apiVersion = networkApi;
    name = "${hostName}-vnet";
    properties = {
      addressSpace.addressPrefixes = [ "10.0.0.0/16" ];
      subnets = [
        {
          name = subnet;
          properties.addressPrefix = "10.0.0.0/24";
        }
      ];
    };
  };

  publicIp = {
    inherit location;
    type = "Microsoft.Network/publicIPAddresses";
    apiVersion = networkApi;
    name = "${hostName}-ip";
    sku.name = "Standard";
    properties = {
      publicIPAddressVersion = "IPv4";
      publicIPAllocationMethod = "Static";
      dnsSettings.domainNameLabel = label;
    };
  };

  nic = {
    inherit location;
    type = "Microsoft.Network/networkInterfaces";
    apiVersion = networkApi;
    name = "${hostName}-nic";
    dependsOn = map id [
      nsg
      vnet
      publicIp
    ];
    properties = {
      networkSecurityGroup.id = id nsg;
      ipConfigurations = [
        {
          name = "ipconfig1";
          properties = {
            privateIPAllocationMethod = "Dynamic";
            publicIPAddress.id = id publicIp;
            subnet.id = "[resourceId('${vnet.type}/subnets', '${vnet.name}', '${subnet}')]";
          };
        }
      ];
    };
  };

  trafficManager = suffix: dnsLabel: {
    type = "Microsoft.Network/trafficManagerProfiles";
    apiVersion = "2022-04-01";
    name = "${hostName}-${suffix}";
    location = "global";
    dependsOn = [ (id publicIp) ];
    properties = {
      profileStatus = "Enabled";
      trafficRoutingMethod = "Priority";
      dnsConfig = {
        relativeName = dnsLabel;
        ttl = 30;
      };
      monitorConfig = {
        protocol = "HTTP";
        port = 80;
        path = "/";
      };
      endpoints = [
        {
          name = hostName;
          type = "Microsoft.Network/trafficManagerProfiles/azureEndpoints";
          properties = {
            targetResourceId = id publicIp;
            endpointStatus = "Enabled";
            # This name is used for multiple HTTPS services, not a single health check.
            alwaysServe = "Enabled";
            priority = 1;
          };
        }
      ];
    };
  };

  vmProperties = {
    hardwareProfile.vmSize = "Standard_B4als_v2";
    diagnosticsProfile.bootDiagnostics.enabled = true;
    networkProfile.networkInterfaces = [ { id = id nic; } ];
  };

  ubuntuVmProperties = vmProperties // {
    securityProfile = {
      securityType = "TrustedLaunch";
      uefiSettings = {
        secureBootEnabled = false;
        vTpmEnabled = true;
      };
    };
    storageProfile = {
      diskControllerType = "SCSI";
      imageReference = {
        publisher = "Canonical";
        offer = "ubuntu-24_04-lts";
        sku = "server";
        version = "latest";
      };
      osDisk = {
        name = "${hostName}-disk";
        createOption = "FromImage";
        deleteOption = "Detach";
        diskSizeGB = 128;
        managedDisk.storageAccountType = "Premium_LRS";
      };
    };
    osProfile = {
      computerName = hostName;
      adminUsername = username;
      linuxConfiguration = {
        disablePasswordAuthentication = true;
        ssh.publicKeys = map (keyData: {
          inherit keyData;
          path = "${homeDirectory}/.ssh/authorized_keys";
        }) keys;
      };
    };
  };

  osDiskId = "parameters('osDiskId')";
  attachedVmProperties = vmProperties // {
    storageProfile = {
      diskControllerType = "SCSI";
      osDisk = {
        name = "[last(split(${osDiskId}, '/'))]";
        createOption = "Attach";
        deleteOption = "Detach";
        osType = "Linux";
        managedDisk.id = "[${osDiskId}]";
      };
    };
  };

  vm = {
    inherit location;
    type = "Microsoft.Compute/virtualMachines";
    apiVersion = "2024-11-01";
    name = hostName;
    dependsOn = [ (id nic) ];
    condition = "[parameters('deployVm')]";
    properties = "[if(empty(${osDiskId}), variables('ubuntuVmProperties'), variables('attachedVmProperties'))]";
  };
in
{
  system.build.azureTemplate = pkgs.writeText "homelab-azure.json" (
    builtins.toJSON {
      "$schema" = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#";
      contentVersion = "1.0.0.0";
      parameters = {
        deployVm = {
          type = "bool";
          defaultValue = true;
          metadata.description = "Set false to deploy only the network in Incremental mode.";
        };
        osDiskId = {
          type = "string";
          defaultValue = "";
          metadata.description = "Resource ID of an installed Gen2 Linux OS disk. Leave empty to use the Ubuntu image.";
        };
        publicApps = {
          type = "bool";
          defaultValue = false;
          metadata.description = "Expose the web and camera ports only after private app onboarding.";
        };
      };
      variables = {
        inherit ubuntuVmProperties attachedVmProperties;
        publicRules = [
          (ingress "tailscale" 100 "Udp" [ 41641 3478 ] "*")
          (ingress "headscale" 110 "Tcp" [ 443 ] "*")
          # Only unused ports get through to the VM's probe-detecting firewall.
          (ingress "bait" 120 "Tcp" [
            21
            23
            445
            1433
            3306
            3389
            5900
            6379
            27017
          ] "*")
        ];
        appRules =
          lib.optional (appPorts != [ ]) (ingress "web-apps" 125 "Tcp" appPorts "*")
          ++ lib.optional (mediaPorts != [ ]) (ingress "camera-media" 130 "Udp" mediaPorts "*");
      };
      resources = [
        nsg
        vnet
        publicIp
        nic
        (trafficManager "apps" label)
        (trafficManager "identity" identityLabel)
        vm
      ];
      outputs = {
        publicIpv4 = {
          type = "string";
          value = "[reference(${resourceId publicIp.type publicIp.name}, '${publicIp.apiVersion}').ipAddress]";
        };
        loginServer = {
          type = "string";
          value = loginServer;
        };
        domain = {
          type = "string";
          value = domain;
        };
        identityDomain = {
          type = "string";
          value = identityDomain;
        };
      };
    }
  );
}
