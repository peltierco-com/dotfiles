{
  imports = [ ../../modules/profiles/server.nix ];
  fleet.disk.device = "/dev/disk/by-id/nvme-KBG50ZNS256G_NVMe_KIOXIA_256GB_923PGSD8Q69K";
  system.stateVersion = "26.11";
}
