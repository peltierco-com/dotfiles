{ pkgs, config, ... }: {
  system.stateVersion = "26.11";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;
  system.autoUpgrade = {
    enable = true;
    flake = "github:peltierco-com/dotfiles/configs/nixos#${config.networking.hostName}";
    flags = [
      "--refresh"
    ];
    dates = "04:00"; # Daily at 4 AM; adjust or use "weekly"
    allowReboot = false;
  };

  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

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