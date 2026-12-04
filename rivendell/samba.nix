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

  # mDNS: `rivendell.local` resolves and the share shows up in Finder's Network sidebar.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings = {
      server.allow-interfaces = [ "br0" ]; # LAN only, not incusbr0
      publish = { disable-publishing = false; publish-addresses = true; };
    };
    extraServiceFiles.smb = ''
      <?xml version="1.0" standalone='no'?>
      <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
      <service-group>
        <name replace-wildcards="yes">%h</name>
        <service><type>_smb._tcp</type><port>445</port></service>
      </service-group>
    '';
  };
}
