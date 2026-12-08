{ ... }: {
  imports = [ ./hardware-configuration.nix ];

  networking.hostName = "server";
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  services.openssh.enable = true;
  system.stateVersion = "24.11"; # Match the NixOS version you first install
}