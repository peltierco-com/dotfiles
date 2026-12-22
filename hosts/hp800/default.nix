# Backup host: pulls /, /var and /home from every ZFS host in the fleet. Runs nothing else.
{ config, inputs, lib, pkgs, ... }:
let
  # every other host with zfs-source enabled, so a new ZFS host is picked up on the next deploy
  sources = lib.filterAttrs (name: host: name != "hp800" && host.config.fleet.services.zfs-source.enable)
    inputs.self.nixosConfigurations;
in {
  imports = [ ../../modules/profiles/server.nix ];
  fleet.disk.device = "/dev/disk/by-id/nvme-KBG50ZNS256G_NVMe_KIOXIA_256GB_923PGSD8Q69K";
  fleet.services.zfs-source.enable = false;
  system.stateVersion = "26.11";

  boot.zfs.extraPools = [ "tank" ];   # created by hand and kept out of disko, so a reinstall can't wipe it
  boot.zfs.requestEncryptionCredentials = false;   # don't stop boot for tank's passphrase; unlock it over SSH

  sops.secrets.syncoid-key.owner = "syncoid";
  services.syncoid = {
    enable = true;
    interval = "*:15";   # sanoid snapshots on the hour
    sshKey = config.sops.secrets.syncoid-key.path;
    localTargetAllow = [ "create" "mount" "receive" ];   # no destroy, no rollback
    commonArgs = [
      "--no-sync-snap" "--no-rollback" "--compress=none"
      "--skip-parent" "--exclude-datasets=^rpool/(nix|reserved)$"
      "--sshoption=StrictHostKeyChecking=accept-new"
    ];
    commands = lib.mapAttrs (name: host: {
      source = "syncoid@${host.config.fleet.services.zfs-source.address}:rpool";
      target = "tank/${name}";
      recursive = true;
      sendOptions = "L c";   # send blocks as stored, already zstd-compressed
      recvOptions = "u";     # never mount
      service.serviceConfig.ExecStartPre = lib.mkBefore [ "+/run/booted-system/sw/bin/zfs create -p tank/${name}" ];
    }) sources;
  };

  # prune only: the snapshots come from the sources
  services.sanoid = {
    enable = sources != { };
    datasets = lib.mapAttrs' (name: _: lib.nameValuePair "tank/${name}" {
      recursive = true; processChildrenOnly = true;
      hourly = 48; daily = 90; monthly = 12; autosnap = false; autoprune = true;
    }) sources;
  };
  environment.systemPackages = [ pkgs.sanoid ];   # sanoid --monitor-snapshots, used by status
}
