# Laptop or desktop with a GUI.
{ lib, ... }: {
  imports = [ ../../disko/zfs.nix ];
  fleet.disk.encrypt = true;
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking.networkmanager.enable = true;
  users.users.admin.extraGroups = [ "networkmanager" ];
  services.pipewire = { enable = true; pulse.enable = true; };
  fleet.services.desktop.enable = lib.mkDefault true;
  fleet.services.bitwarden.enable = lib.mkDefault true;
}
