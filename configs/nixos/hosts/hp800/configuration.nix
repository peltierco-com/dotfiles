{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  networking.hostName = "hp800";
  networking.hostId = "20dc8ab7";

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    # disko automatically sets boot.loader.grub.devices
  };

  services.openssh.enable = true;
  system.stateVersion = "24.11";
}