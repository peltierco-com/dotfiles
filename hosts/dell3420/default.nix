{
  imports = [ ../../modules/profiles/workstation.nix ];
  fleet.disk.device = "/dev/disk/by-id/nvme-KBG40ZNS256G_NVMe_KIOXIA_256GB_51OPC1KEQXA3";
  fleet.services.zfs-source.address = "192.168.64.249";   # DHCP reservation
  system.stateVersion = "26.11";
}
