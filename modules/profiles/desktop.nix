{ lib, ... }: {
  imports = [ ../../disko/zfs.nix ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  fleet.services.workstation.enable = lib.mkDefault true;
}
