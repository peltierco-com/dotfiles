{ pkgs, ... }: {
  system.stateVersion = "26.11";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  time.timeZone = "America/Chicago";

  services.openssh.enable = true;
  users.users.npeltier = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK2/yZ0Bu9O9vtRg0HUetq5yeJIG19mg/sCET3K+soL0 nik.peltier@gmail.com" ];
    hashedPassword = "$y$j9T$zkBmkGeVab3NuXcg9JQ88.$Unhrd3Z4CCJ1YBRvUjxc0PTJPXd5IYLL8hDNnPJpg17";
  };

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
    efi.canTouchEfiVariables = true;
  };

  environment.systemPackages = with pkgs; [ 
    curl
    fio
    git
    iperf3
    nano
    vim
    zsh
  ];
}