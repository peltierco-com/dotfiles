# Physical headless server.
{
  imports = [ ../../disko/zfs.nix ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  documentation.enable = false;
}
