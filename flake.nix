{
  description = "NAS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko-zfs = {
      url = "github:numtide/disko-zfs";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.disko.follows = "disko";
    };
  };

  outputs = { nixpkgs, disko, disko-zfs, ... }: {
    nixosConfigurations.rivendell = nixpkgs.lib.nixosSystem {
      modules = [
        disko.nixosModules.disko
        disko-zfs.nixosModules.default
        ./rivendell/configuration.nix
        ./rivendell/disko.nix
      ];
    };
  };
}
