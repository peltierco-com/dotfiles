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

  # --- Hyprland ---
  programs.hyprland = {
    enable = true;
    withUWSM = true;
    xwayland.enable = true;
  };

  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-hyprland
      pkgs.xdg-desktop-portal-gtk
    ];
    config = {
      common.default = "gtk";
      hyprland.default = [
        "hyprland"
        "gtk"
      ];
    };
  };

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}