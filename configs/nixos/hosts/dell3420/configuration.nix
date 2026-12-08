{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  networking.hostName = "dell3420";
  networking.hostId = "cf0f5a90";

}