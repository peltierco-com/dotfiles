{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/desktop_server.nix
  ];

  networking.hostName = "hp800";
  networking.hostId = "20dc8ab7";

}