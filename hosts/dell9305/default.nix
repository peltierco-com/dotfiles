{
  imports = [ ../../modules/profiles/workstation.nix ];
  fleet.disk.device = "/dev/nvme0n1";
  system.stateVersion = "26.11";
}
