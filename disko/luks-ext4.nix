# Workstations: ESP + LUKS + ext4 on the boot disk.
{ config, ... }: {
  disko.devices.disk.boot = {
    type = "disk";
    device = config.fleet.disk.device;
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G"; type = "EF00";
          content = { type = "filesystem"; format = "vfat"; mountpoint = "/boot";
                      mountOptions = [ "umask=0077" ]; };
        };
        luks = {
          size = "100%";
          content = {
            type = "luks"; name = "crypted";
            passwordFile = "/tmp/secret.key";   # supplied by nixos-anywhere at install
            settings.allowDiscards = true;
            content = { type = "filesystem"; format = "ext4"; mountpoint = "/";
                        mountOptions = [ "noatime" ]; };
          };
        };
      };
    };
  };
}
