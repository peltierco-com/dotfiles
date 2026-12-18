{ lib, ... }: {
  imports = [ ../../disko/luks-ext4.nix ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  fleet.services.workstation.enable = lib.mkDefault true;
  fleet.services.bitwarden.enable = lib.mkDefault true;
  fleet.services.desktop.enable = lib.mkDefault true;
}
