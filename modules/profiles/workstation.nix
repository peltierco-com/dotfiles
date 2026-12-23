# Laptop or desktop with a GUI.
{ config, lib, ... }:
let
  # sops encrypts only the values, so the <name>_ssid keys in the file list the networks
  wifi = lib.concatMap (line: lib.optionals (lib.hasInfix "_ssid=" line) [ (lib.head (lib.splitString "_ssid=" line)) ])
    (lib.splitString "\n" (builtins.readFile ../../secrets/wifi.env));
in {
  imports = [ ../../disko/zfs.nix ];
  fleet.disk.encrypt = true;
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  networking.networkmanager.enable = true;
  networking.networkmanager.ensureProfiles = {
    environmentFiles = [ config.sops.secrets.wifi.path ];
    profiles = lib.genAttrs wifi (name: {
      connection = { id = name; type = "wifi"; };
      wifi.ssid = "\${${name}_ssid}";   # filled in from the secret when the service starts
      wifi-security = { key-mgmt = "wpa-psk"; psk = "\${${name}_psk}"; };
    });
  };
  sops.secrets.wifi = {
    sopsFile = ../../secrets/wifi.env;
    format = "dotenv";
    key = "";   # the whole file
    restartUnits = [ "NetworkManager-ensure-profiles.service" ];
  };
  users.users.admin.extraGroups = [ "networkmanager" ];
  services.pipewire = { enable = true; pulse.enable = true; };
  fleet.services.desktop.enable = lib.mkDefault true;
}
