{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      ifExists = f: lib.mkIf (builtins.pathExists f) f;   # file appears after first install
      host = name: let dir = ./hosts/${name}; in lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.sops-nix.nixosModules.sops
          ./modules/common.nix
          dir
          {
            networking.hostName = name;
            system.configurationRevision = self.rev or self.dirtyRev or "unknown";   # read by status
            nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";   # until facter.json exists
            hardware.facter.reportPath = ifExists (dir + "/facter.json");
            sops.defaultSopsFile = ifExists (dir + "/secrets.yaml");
          }
        ];
      };
      names = builtins.attrNames (builtins.readDir ./hosts);
    in {
      nixosConfigurations = lib.genAttrs names host;
      # what nix run .#build builds: every host's system closure
      checks.x86_64-linux = lib.mapAttrs (_: c: c.config.system.build.toplevel) self.nixosConfigurations;
      # nix build .#installer -> ISO for physical machines, with your SSH key
      packages.x86_64-linux.installer =
        (lib.nixosSystem { modules = [ ./installer.nix ]; }).config.system.build.isoImage;
      # nix run .#<name> runs scripts/<name>.sh with tools pinned by flake.lock
      apps.x86_64-linux = lib.mapAttrs' (f: _: let name = lib.removeSuffix ".sh" f; in
        lib.nameValuePair name {
          type = "app";
          program = lib.getExe (pkgs.writeShellApplication {
            inherit name;
            runtimeInputs = with pkgs; [ nixos-anywhere nixos-rebuild ssh-to-age sops bitwarden-cli git openssh jq curl attic-client ];
            text = builtins.readFile ./scripts/${f};
          });
        }) (builtins.readDir ./scripts);
    };
}
