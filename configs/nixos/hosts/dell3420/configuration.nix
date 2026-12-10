{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/desktop.nix
  ];

  networking.hostName = "dell3420";
  networking.hostId = "cf0f5a90";

}