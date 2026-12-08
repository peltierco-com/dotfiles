{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  networking.hostName = "dell3420";
  networking.hostId = "cf0f5a90";

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    # disko automatically sets boot.loader.grub.devices
  };

  services.openssh.enable = true;
  system.stateVersion = "24.11";
}