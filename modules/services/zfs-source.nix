# Snapshot /, /var and /home, and let hp800 pull them. On for every ZFS host (disko/zfs.nix).
{ config, lib, ... }:
let
  cfg = config.fleet.services.zfs-source;
  datasets = [ "rpool/root" "rpool/var" "rpool/home" ];
in {
  options.fleet.services.zfs-source = {
    enable = lib.mkEnableOption "ZFS snapshots and replication to hp800";
    address = lib.mkOption {
      type = lib.types.str;   # no default: a source without one fails to evaluate
      description = "IP or name hp800 reaches this host at";
    };
  };

  config = lib.mkIf cfg.enable {
    services.sanoid = {
      enable = true;
      datasets = lib.genAttrs datasets (_: { hourly = 24; daily = 30; monthly = 1; autosnap = true; autoprune = true; });
    };

    # hp800 logs in as this user, which can send snapshots but not change or delete them
    users.groups.syncoid = { };
    users.users.syncoid = {
      isSystemUser = true;
      group = "syncoid";
      useDefaultShell = true;
      openssh.authorizedKeys.keys = [ "restrict ${lib.fileContents ../../hosts/hp800/syncoid.pub}" ];
    };
    systemd.services.zfs-allow-syncoid = {
      wantedBy = [ "multi-user.target" ];
      after = [ "zfs.target" ];
      serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
      script = lib.concatMapStrings (d: "${config.boot.zfs.package}/bin/zfs allow -u syncoid send,hold ${d}\n") datasets;
    };
  };
}
