# Proves the skeleton builds in CI. Delete once the first real host exists.
{
  imports = [ ../../modules/profiles/server.nix ];
  fleet.disk.device = "/dev/disk/by-id/placeholder";
  system.stateVersion = "26.11";
}
