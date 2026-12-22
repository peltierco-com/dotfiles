# Cloud and physical servers: ESP + ZFS pool on the boot disk, inside LUKS when fleet.disk.encrypt is set.
{ config, lib, ... }:
let
  ds = mountpoint: { type = "zfs_fs"; inherit mountpoint; options.mountpoint = "legacy"; };
  pool = { type = "zfs"; pool = "rpool"; };
  luks = {
    type = "luks"; name = "crypted";
    passwordFile = "/tmp/secret.key";   # supplied by nixos-anywhere at install
    settings.allowDiscards = true;
    content = pool;
  };
in {
  # ZFS needs a unique 8-hex hostId; derive it so no host has to set one
  networking.hostId = builtins.substring 0 8 (builtins.hashString "sha256" config.networking.hostName);
  services.zfs.autoScrub.enable = true;   # monthly integrity check; weekly TRIM is on by default
  fleet.services.zfs-source.enable = lib.mkDefault true;   # replicated to hp800
  # the pool import gives up after about a minute, so start it only once the passphrase is in
  boot.initrd.systemd.services.zfs-import-rpool.after =
    lib.mkIf config.fleet.disk.encrypt [ "systemd-cryptsetup@crypted.service" ];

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
          pool = { size = "100%"; content = if config.fleet.disk.encrypt then luks else pool; };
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
