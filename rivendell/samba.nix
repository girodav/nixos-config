# SMB share for tank/data, readable and writable by one user only.
# The Samba password is a secret and lives in Samba's own database: set it by hand with
# `sudo smbpasswd -a girodav` (lost on a fresh install), see README.
# Ownership of /srv/data lives in the dataset: `sudo chown girodav: /srv/data` once.
{ ... }:

{
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "server min protocol" = "SMB3";
        "map to guest" = "never";
      };
      data = {
        path = "/srv/data";
        "valid users" = "girodav";
        "read only" = "no";
        browseable = "yes";
        "guest ok" = "no";
        "create mask" = "0664";
        "directory mask" = "0775";
      };
    };
  };
}
