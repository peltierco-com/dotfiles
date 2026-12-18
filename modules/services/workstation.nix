# Workstation setup for laptops (enabled by the laptop profile).
{ config, lib, ... }: {
  options.fleet.services.workstation.enable = lib.mkEnableOption "graphical workstation";

  config = lib.mkIf config.fleet.services.workstation.enable {
    networking.networkmanager.enable = true;
    users.users.admin.extraGroups = [ "networkmanager" ];
    services.pipewire = { enable = true; pulse.enable = true; };
    # TODO: pick a desktop environment, e.g. services.desktopManager.plasma6.enable = true;
  };
}
