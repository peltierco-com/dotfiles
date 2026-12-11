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

  # Native GNOME RDP backend & CLI
  services.gnome.gnome-remote-desktop.enable = true;
  environment.systemPackages = with pkgs; [
    gnome-remote-desktop
  ];

  # Ensure the systemd unit starts automatically with the graphical target
  systemd.services.gnome-remote-desktop.wantedBy = [ "graphical.target" ];

  networking.firewall.allowedTCPPorts = [ 3389 ];
  networking.firewall.allowedUDPPorts = [ 3389 ]

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}