# Cloud VM (BIOS or UEFI).
{ config, ... }: {
  imports = [ ../../disko/zfs.nix ];
  boot.loader.grub = { enable = true; efiSupport = true; efiInstallAsRemovable = true; };
  boot.kernelParams = [ "zfs.zfs_arc_max=536870912" ];   # 512 MiB ARC on small VMs
  documentation.enable = false;

  # Cloud servers aren't on the home LAN: they reach the cache through the tailnet's subnet route.
  # OAuth client secret (auth_keys scope, tag:cloud); never expires.
  sops.secrets.tailscale-oauth.sopsFile = ../../secrets/cloud.yaml;
  services.tailscale = {
    enable = true;
    authKeyFile = config.sops.secrets.tailscale-oauth.path;
    authKeyParameters = { preauthorized = true; ephemeral = false; };   # OAuth keys default to ephemeral
    extraUpFlags = [ "--advertise-tags=tag:cloud" "--accept-routes" ];
  };
}
