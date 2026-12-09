{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  networking.hostName = "arm1";
  networking.hostId = "6ed43d48";

}