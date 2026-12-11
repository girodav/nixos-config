# SMB share for tank/data, readable and writable by one user only.
# The Samba password is the sops secret `samba-girodav`; it is loaded into Samba's database at boot.
# Ownership of /tank/data lives in the dataset: `sudo chown girodav: /tank/data` once.
{ config, ... }:

{
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "server min protocol" = "SMB3";
      };
      data = {
        path = "/tank/data";
        "valid users" = "girodav";
        "read only" = "no";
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

  sops.secrets.samba-girodav.restartUnits = [ "samba-girodav-password.service" ];

  # smbpasswd -a also updates an existing user, so this is safe on every boot.
  systemd.services.samba-girodav-password = {
    wantedBy = [ "multi-user.target" ];
    before = [ "samba-smbd.service" ];
    serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
    script = ''
      pw=$(cat ${config.sops.secrets.samba-girodav.path})
      printf '%s\n%s\n' "$pw" "$pw" | ${config.services.samba.package}/bin/smbpasswd -a -s girodav
    '';
  };
}
