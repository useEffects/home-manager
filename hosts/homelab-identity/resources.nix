{
  config,
  pkgs,
  ...
}:

let
  inherit (config.networking) hostName;
  location = "[parameters('location')]";
  networkApi = "2024-05-01";
  resourceId = type: name: "resourceId('${type}', '${name}')";
  id = resource: "[${resourceId resource.type resource.name}]";
  osDiskId = "parameters('osDiskId')";
  subnet = "default";

  ingress = name: priority: access: protocol: destinationPortRange: {
    inherit name;
    properties = {
      inherit
        priority
        access
        protocol
        destinationPortRange
        ;
      direction = "Inbound";
      sourcePortRange = "*";
      sourceAddressPrefix = "*";
      destinationAddressPrefix = "*";
    };
  };

  nsg = {
    inherit location;
    type = "Microsoft.Network/networkSecurityGroups";
    apiVersion = networkApi;
    name = "${hostName}-nsg";
    properties.securityRules = "[concat(variables('privateRules'), if(parameters('publicApps'), variables('httpsRules'), json('[]')))]";
  };

  vnet = {
    inherit location;
    type = "Microsoft.Network/virtualNetworks";
    apiVersion = networkApi;
    name = "${hostName}-vnet";
    properties = {
      addressSpace.addressPrefixes = [ "10.72.0.0/24" ];
      subnets = [
        {
          name = subnet;
          properties.addressPrefix = "10.72.0.0/26";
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

  disk = {
    inherit location;
    type = "Microsoft.Compute/disks";
    apiVersion = "2024-03-02";
    name = "${hostName}-disk";
    condition = "[empty(${osDiskId})]";
    sku.name = "StandardSSD_LRS";
    properties = {
      creationData.createOption = "Empty";
      diskSizeGB = 64;
      hyperVGeneration = "V2";
      osType = "Linux";
      networkAccessPolicy = "DenyAll";
      publicNetworkAccess = "Disabled";
    };
  };

  vm = {
    inherit location;
    type = "Microsoft.Compute/virtualMachines";
    apiVersion = "2024-11-01";
    name = hostName;
    condition = "[not(empty(${osDiskId}))]";
    dependsOn = [ (id nic) ];
    properties = {
      hardwareProfile.vmSize = "[parameters('vmSize')]";
      diagnosticsProfile.bootDiagnostics.enabled = true;
      networkProfile.networkInterfaces = [ { id = id nic; } ];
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
  };
in
{
  system.build.azureTemplate = pkgs.writeText "${hostName}-azure.json" (
    builtins.toJSON {
      "$schema" = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#";
      contentVersion = "1.0.0.0";
      parameters = {
        location = {
          type = "string";
          defaultValue = "[resourceGroup().location]";
          metadata.description = "Region for the separate identity resources and installed disk.";
        };
        vmSize = {
          type = "string";
          defaultValue = "Standard_B2als_v2";
          metadata.description = "Gen2 x64 SCSI VM size; override only if unavailable in this region.";
        };
        osDiskId = {
          type = "string";
          defaultValue = "";
          metadata.description = "Leave empty to reserve the network and create a blank disk; pass the installed Gen2 Linux disk ID to deploy the VM.";
        };
        publicApps = {
          type = "bool";
          defaultValue = false;
          metadata.description = "Open TCP 443 only after private onboarding and guest public HTTPS are ready.";
        };
      };
      variables = {
        privateRules = [
          (ingress "tailscale" 100 "Allow" "Udp" "41641")
          (ingress "deny-other-inbound" 200 "Deny" "*" "*")
        ];
        httpsRules = [ (ingress "https" 110 "Allow" "Tcp" "443") ];
      };
      resources = [
        nsg
        vnet
        publicIp
        nic
        disk
        vm
      ];
      outputs = {
        publicIpv4 = {
          type = "string";
          value = "[reference(${resourceId publicIp.type publicIp.name}, '${publicIp.apiVersion}').ipAddress]";
        };
        osDiskId = {
          type = "string";
          value = "[if(empty(${osDiskId}), ${resourceId disk.type disk.name}, ${osDiskId})]";
        };
      };
    }
  );
}
