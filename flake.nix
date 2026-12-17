{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    comin.url = "github:nlewo/comin";
    comin.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      ifExists = f: lib.mkIf (builtins.pathExists f) f;   # file appears after first install
      host = name: let dir = ./hosts/${name}; in lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.sops-nix.nixosModules.sops
          inputs.comin.nixosModules.comin
          ./modules/common.nix
          dir
          {
            networking.hostName = name;
            nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";   # until facter.json exists
            hardware.facter.reportPath = ifExists (dir + "/facter.json");
            sops.defaultSopsFile = ifExists (dir + "/secrets.yaml");
          }
        ];
      };
      names = builtins.attrNames (builtins.readDir ./hosts);
    in {
      nixosConfigurations = lib.genAttrs names host;
      # what CI builds: every host's system closure
      checks.x86_64-linux = lib.mapAttrs (_: c: c.config.system.build.toplevel) self.nixosConfigurations;
      # nix build .#installer -> ISO for physical machines, with your SSH key
      packages.x86_64-linux.installer =
        (lib.nixosSystem { modules = [ ./installer.nix ]; }).config.system.build.isoImage;
    };
}
