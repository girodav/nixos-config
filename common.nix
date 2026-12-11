# Shared by every host: SSH access, the one admin user, nix settings.
{ ... }:

{
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
  };

  # Key-only user, so sudo can't prompt for a password.
  security.sudo.wheelNeedsPassword = false;
  users.users.girodav = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEFUXy3ekhkpYc5Uum2Q46GdQcMz/NryC0UZ3u6YirZA girodav@Davides-MBP-2.fritz.box"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMiKC+8vxeuJkUJjBJ8PIP4lr4cZf9Iqjdj8xAWyjrZ8 girardi@girardis-MacBook-Pro.local"
    ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Secrets: encrypted in secrets.yaml, decrypted at activation with the age key placed on the host
  # by `just install` (or `just sops-key <host>` once). Declare each secret where it is used.
  sops = {
    defaultSopsFile = ./secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/key.txt";
  };
}
