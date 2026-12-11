{ ... }:

{
  imports = [ ../common.nix ../maintenance.nix ../alerts.nix ./idp.nix ];

  networking.hostName = "gondor";
  time.timeZone = "Europe/Dublin";

  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "ahci" "sd_mod" ];
  hardware.enableRedistributableFirmware = true;
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  system.stateVersion = "26.11";
}
