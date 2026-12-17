# Cloud servers, physical servers, desktops: ESP + ZFS pool on the boot disk.
{ config, ... }:
let ds = mountpoint: { type = "zfs_fs"; inherit mountpoint; options.mountpoint = "legacy"; };
in {
  # ZFS needs a unique 8-hex hostId; derive it so no host has to set one
  networking.hostId = builtins.substring 0 8 (builtins.hashString "sha256" config.networking.hostName);
  services.zfs.autoScrub.enable = true;   # monthly integrity check; weekly TRIM is on by default
  boot.zfs.forceImportRoot = false;      # the 26.11 default; safer for the root pool

  disko.devices = {
    disk.boot = {
      type = "disk";
      device = config.fleet.disk.device;
      content = {
        type = "gpt";
        partitions = {
          bios = { size = "1M"; type = "EF02"; };   # harmless on UEFI-only machines
          ESP = {
            size = "1G"; type = "EF00";
            content = { type = "filesystem"; format = "vfat"; mountpoint = "/boot";
                        mountOptions = [ "umask=0077" ]; };
          };
          pool = { size = "100%"; content = { type = "zfs"; pool = "rpool"; }; };
        };
      };
    };
    zpool.rpool = {
      type = "zpool";
      options.ashift = "12";
      rootFsOptions = {
        mountpoint = "none";
        compression = "zstd";
        atime = "off";
        xattr = "sa";
        acltype = "posixacl";
      };
      datasets = {
        root = ds "/";
        nix  = ds "/nix";
        var  = ds "/var";
        home = ds "/home";
        reserved = { type = "zfs_fs"; options = { mountpoint = "none"; refreservation = "2G"; }; };
      };
    };
  };
}
