{ modulesPath, ... }: {
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix" ];
  nixpkgs.hostPlatform = "x86_64-linux";
  users.users.root.openssh.authorizedKeys.keys = import ./admin-keys.nix;
}
