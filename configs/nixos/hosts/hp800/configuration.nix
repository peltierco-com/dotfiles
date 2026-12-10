{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/desktop.nix
  ];

  networking.hostName = "hp800";
  networking.hostId = "20dc8ab7";

}