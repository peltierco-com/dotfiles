# Cloud VM (BIOS or UEFI).
{ config, ... }: {
  imports = [ ../../disko/zfs.nix ];
  boot.loader.grub = { enable = true; efiSupport = true; efiInstallAsRemovable = true; };
  boot.kernelParams = [ "zfs.zfs_arc_max=536870912" ];   # 512 MiB ARC on small VMs
  documentation.enable = false;

  # Cloud servers aren't on the home LAN: they join the tailnet to reach the cache.
  # OAuth client secret (auth_keys scope, tag:cloud); never expires.
  sops.secrets.tailscale-oauth.sopsFile = ../../secrets/cloud.yaml;
  services.tailscale = {
    enable = true;
    authKeyFile = config.sops.secrets.tailscale-oauth.path;
    authKeyParameters.preauthorized = true;
    extraUpFlags = [ "--advertise-tags=tag:cloud" ];
  };
  # Phase 4: substituters = [ "https://attic.<tailnet>.ts.net/fleet" ] (off the LAN, via tailnet)
}
