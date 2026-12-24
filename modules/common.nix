# Level 1: every host.
{ config, lib, ... }:
let keys = import ../admin-keys.nix;
in {
  # Level 3: every optional service is available; profiles and hosts enable them.
  imports = map (f: ./services/${f}) (builtins.attrNames (builtins.readDir ./services));

  options.fleet.disk.device = lib.mkOption {
    type = lib.types.str;   # no default: a host without one fails to evaluate
    description = "/dev/disk/by-id path of the boot disk";
  };
  options.fleet.disk.encrypt = lib.mkEnableOption "LUKS on the boot disk, unlocked by passphrase at boot";

  config = {
    nix.settings = {
      # the fleet cache on the NAS, next to cache.nixos.org; Nix checks signatures
      substituters = [ "https://attic.peltierco.com/fleet" ];
      trusted-public-keys = [ "fleet:BnC8LNRmbUBT9GaRa5MUx3EBaHXZqJu6CT8BQl7oV6k=" ];
      connect-timeout = 5;   # off the LAN, fall through quickly
      fallback = true;       # build locally rather than fail
      always-allow-substitutes = true;   # take even tiny NixOS files from the cache
      experimental-features = [ "nix-command" "flakes" ];
    };

    # keep /nix and the boot menu from growing forever
    nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };
    nix.optimise.automatic = true;
    boot.loader.systemd-boot.configurationLimit = 10;
    boot.loader.grub.configurationLimit = 10;   # cloud servers
    boot.loader.systemd-boot.editor = false;    # editing a boot entry at the console would give root without a password

    # key-only SSH, and users exist only as declared here. root takes keys too: deploys log in as root.
    services.openssh = {
      enable = true;
      settings = { PasswordAuthentication = false; KbdInteractiveAuthentication = false; PermitRootLogin = "prohibit-password"; };
    };
    users.users.root.openssh.authorizedKeys.keys = keys;
    users.mutableUsers = false;
    users.users.admin = {   # log in as admin, sudo with admin's password
      isNormalUser = true;
      extraGroups = [ "wheel" ];
      openssh.authorizedKeys.keys = keys;
      hashedPasswordFile = config.sops.secrets.admin-password.path;
    };
    sops.secrets.admin-password = { sopsFile = ../secrets/common.yaml; neededForUsers = true; };

    zramSwap.enable = true;
  };
}
