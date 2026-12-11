{ pkgs, ... }:

{
  imports = [ ../common.nix ./storage.nix ./networking.nix ./incus.nix ./samba.nix ../maintenance.nix ../alerts.nix ];

  networking.hostName = "rivendell";
  networking.hostId = "8f3a2b1c"; # required by ZFS; unique per machine
  time.timeZone = "Europe/Dublin";

  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" ];
  hardware.enableRedistributableFirmware = true;
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  environment.systemPackages = [ pkgs.newt ]; # whiptail, only here to support the community (Proxmox helper) scripts

  system.stateVersion = "26.05";
}
