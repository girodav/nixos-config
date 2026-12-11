{
  description = "NAS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, disko, sops-nix, ... }: {
    nixosConfigurations.rivendell = nixpkgs.lib.nixosSystem {
      modules = [
        disko.nixosModules.disko
        sops-nix.nixosModules.sops
        ./rivendell/configuration.nix
        ./rivendell/disko.nix
      ];
    };
    nixosConfigurations.gondor = nixpkgs.lib.nixosSystem {
      modules = [
        disko.nixosModules.disko
        sops-nix.nixosModules.sops
        ./gondor/configuration.nix
        ./gondor/disko.nix
      ];
    };
  };
}
