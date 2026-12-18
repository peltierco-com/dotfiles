{ lib, ... }: {
  imports = [ ../../disko/luks-ext4.nix ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking.networkmanager.enable = true;
  users.users.admin.extraGroups = [ "networkmanager" ];
  services.pipewire = { enable = true; pulse.enable = true; };
  fleet.services.desktop.enable = lib.mkDefault true;
  fleet.services.bitwarden.enable = lib.mkDefault true;
  # build updates in the background; switch after `comin confirmation accept`
  services.comin = { deployConfirmer.mode = "manual"; desktop.enable = true; };
}
