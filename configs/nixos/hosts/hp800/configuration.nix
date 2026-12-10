{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ../../modules/desktop.nix
  ];

  networking.hostName = "hp800";
  networking.hostId = "20dc8ab7";

  systemd.sleep.settings.Sleep = {
  AllowSuspend = "no";
  AllowHibernation = "no";
  AllowHybridSleep = "no";
  AllowSuspendThenHibernate = "no";
};
systemd.targets = {
  sleep.enable = false;
  suspend.enable = false;
  hibernate.enable = false;
  hybrid-sleep.enable = false;
};
}