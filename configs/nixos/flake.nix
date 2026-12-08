{
  description = "Multi-host NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, disko, ... }@inputs:
    let
      mkHost = hostName: system: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs; };
        modules = [
          disko.nixosModules.disko
          ./modules/common.nix
          ./hosts/${hostName}/configuration.nix
        ];
      };
    in {
      nixosConfigurations = {
        hp800 = mkHost "hp800" "x86_64-linux";
        dell3420      = mkHost "dell3420" "x86_64-linux";
      };
    };
}