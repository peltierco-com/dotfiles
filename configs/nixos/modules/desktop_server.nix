# Server desktop environment
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # --- xfce Desktop ---
  services.xserver = {
    enable = true;
    desktopManager.xfce.enable = true;
  };

  # --- Remote Desktop (xrdp) ---
  services.xrdp = {
    enable = true;
    defaultWindowManager = "xfce4-session";
    openFirewall = true;
  };
  services.displayManager.autoLogin.enable = false;
  services.getty.autologinUser = null;

  # --- Desktop Applications ---
  environment.systemPackages = with pkgs; [
    google-chrome
  ];
}