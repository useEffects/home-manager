{ lib, ... }:

{
  disko.devices.disk.os = {
    # Azure Gen2 reserves LUN 0 on this SCSI controller for the OS disk.
    device = lib.mkDefault "/dev/disk/by-path/acpi-VMBUS:00-vmbus-f8b3781a1e824818a1c363d806ec15bb-lun-0";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        esp = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };

  # A larger Azure disk is picked up at the next boot.
  boot.growPartition = true;
  fileSystems."/".autoResize = true;
}
