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
  
  # --- Enable RDP ---
 services.gnome.gnome-remote-desktop.enable = true;
 services.xrdp = {
    enable = true;
    defaultWindowManager = "${pkgs.gnome-session}/bin/gnome-session"; # adjust to your desktop/WM
    openFirewall = true;
  };
  services.displayManager.autoLogin.enable = false;
  services.getty.autologinUser = null;

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}