# Snapshot /var and /home hourly, and let Unraid pull them. On for every host (disko/zfs.nix).
# Not /: it is rebuilt from this repo, and holds the SSH host key that decrypts the host's secrets.
{ config, lib, ... }:
let
  cfg = config.fleet.services.zfs-source;
  datasets = [ "rpool/var" "rpool/home" ];
in {
  options.fleet.services.zfs-source.enable = lib.mkEnableOption "ZFS snapshots, pulled by Unraid";

  config = lib.mkIf cfg.enable {
    services.sanoid = {
      enable = true;
      datasets = lib.genAttrs datasets (_: { hourly = 24; daily = 30; monthly = 1; autosnap = true; autoprune = true; });
    };

    # Unraid logs in as this user, which can send snapshots but not change or delete them
    users.groups.syncoid = { };
    users.users.syncoid = {
      isSystemUser = true;
      group = "syncoid";
      useDefaultShell = true;
      openssh.authorizedKeys.keys = [ "restrict ${lib.fileContents ../../nas/backup/key.pub}" ];
    };
    systemd.services.zfs-allow-syncoid = {
      wantedBy = [ "multi-user.target" ];
      after = [ "zfs.target" ];
      serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
      script = lib.concatMapStrings (d: "${config.boot.zfs.package}/bin/zfs allow -u syncoid send,hold ${d}\n") datasets + ''
        # / used to be backed up, and ZFS keeps permissions until they are revoked
        ${config.boot.zfs.package}/bin/zfs unallow -u syncoid rpool/root
      '';
    };
  };
}
