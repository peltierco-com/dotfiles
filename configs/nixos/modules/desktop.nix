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
  systemd.services.gnome-remote-desktop = {
    wantedBy = [ "graphical.target" ];
  };
  networking.firewall.allowedTCPPorts = [ 3389 ];
  services.displayManager.autoLogin.enable = false;
  services.getty.autologinUser = null;

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}