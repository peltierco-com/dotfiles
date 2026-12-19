{ config, lib, pkgs, ... }: {
  options.fleet.services.bitwarden.enable = lib.mkEnableOption "Bitwarden and its SSH agent";
  config = lib.mkIf config.fleet.services.bitwarden.enable {
    environment.systemPackages = [ pkgs.bitwarden-desktop pkgs.bitwarden-cli ];
    services.gnome.gcr-ssh-agent.enable = false;   # Bitwarden is the agent; GNOME would start its own
    environment.extraInit = ''export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"'';
  };
}
