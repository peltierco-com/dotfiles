{ ... }: {
  disko.devices = {
    disk.main = {
      type = "disk";
      device = "/dev/nvme0n1"; # Replace with your target's actual disk from lsblk
      content = {
        type = "gpt";
        partitions = {
          boot = {
            size = "1M";
            type = "EF02"; # Required for BIOS/GRUB compatibility on many VPS providers
          };
          ESP = {
            size = "512M";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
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
  };
}