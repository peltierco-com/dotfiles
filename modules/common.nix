# Level 1: every host.
{ config, lib, ... }:
let
  keys = import ../admin-keys.nix;
  commonSecrets = ../secrets/common.yaml;
in {
  # Level 3: every optional service is available; profiles and hosts enable them.
  imports = map (f: ./services/${f}) (builtins.attrNames (builtins.readDir ./services));

  options.fleet.disk.device = lib.mkOption {
    type = lib.types.str;   # no default: a host without one fails to evaluate
    description = "/dev/disk/by-id path of the boot disk";
  };

  config = lib.mkMerge [
    {
      nix.settings = {
        # the fleet cache on the NAS, tried before cache.nixos.org; Nix checks signatures
        substituters = [ "http://192.168.64.50:8080/fleet" ];
        trusted-public-keys = [ "fleet:BnC8LNRmbUBT9GaRa5MUx3EBaHXZqJu6CT8BQl7oV6k=" ];
        connect-timeout = 5;   # off the LAN, fall through quickly
        fallback = true;       # build locally rather than fail
        experimental-features = [ "nix-command" "flakes" ];
      };

      # keep /nix and the boot menu from growing forever
      nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };
      nix.optimise.automatic = true;
      boot.loader.systemd-boot.configurationLimit = 10;
      boot.loader.grub.configurationLimit = 10;   # cloud servers

      # key-only SSH, and users exist only as declared here
      services.openssh = {
        enable = true;
        settings = { PasswordAuthentication = false; KbdInteractiveAuthentication = false; PermitRootLogin = "no"; };
      };
      users.mutableUsers = false;
      users.users.admin = {   # log in as admin, sudo for root
        isNormalUser = true;
        extraGroups = [ "wheel" ];
        openssh.authorizedKeys.keys = keys;
      };
      security.sudo.wheelNeedsPassword = lib.mkDefault false;   # until admin has a password

      zramSwap.enable = "yes";   # deliberately broken: CI must block this

      # pull-based deploys: follow the deploy branch, which CI moves only after every host built
      services.comin = {
        enable = true;
        remotes = [{
          name = "origin";
          url = "https://github.com/peltierco-com/dotfiles.git";   # public repo: no token
          branches.main.name = "deploy";
        }];
      };
    }

    # admin's password, once secrets/common.yaml exists
    (lib.mkIf (builtins.pathExists commonSecrets) {
      sops.secrets.admin-password = { sopsFile = commonSecrets; neededForUsers = true; };
      users.users.admin.hashedPasswordFile = config.sops.secrets.admin-password.path;
      security.sudo.wheelNeedsPassword = true;
    })
  ];
}
