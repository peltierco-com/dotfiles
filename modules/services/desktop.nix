# GNOME (default session) with Hyprland as a second session at the GDM login screen.
{ config, lib, ... }: {
  options.fleet.services.desktop.enable = lib.mkEnableOption "GNOME and Hyprland desktop";

  config = lib.mkIf config.fleet.services.desktop.enable {
    services.displayManager.gdm.enable = true;
    services.desktopManager.gnome.enable = true;
    services.displayManager.defaultSession = "gnome";
    programs.hyprland.enable = true;
  };
}
