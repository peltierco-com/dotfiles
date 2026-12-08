{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  networking.hostName = "dell3420";
  networking.hostId = "cf0f5a90";

  boot.supportedFilesystems = [ "zfs" ];
  boot.loader = {
    grub = {
      enable = true;
      device = "nodev";
      efiSupport = true;
      # copyKernels is required for ZFS: GRUB cannot read ZFS datasets directly,
      # so kernels must be copied to the EFI partition where GRUB can access them.
      copyKernels = true;
    };
    efi.canTouchEfiVariables = false;
  };

  services.openssh.enable = true;
  system.stateVersion = "24.11";
}