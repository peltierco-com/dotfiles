{ pkgs, ... }: {
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  time.timeZone = "America/Chicago";

  users.users.npeltier = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
    openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK2/yZ0Bu9O9vtRg0HUetq5yeJIG19mg/sCET3K+soL0 nik.peltier@gmail.com" ];
  };

  environment.systemPackages = with pkgs; [ git vim nano curl ];
}