# Desktop environment (GNOME + Hyprland)
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # --- X11 & Display Managers ---
  services.xserver.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # --- GNOME ---
  programs.dconf.enable = true;
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.gnome.games.enable = false;

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}