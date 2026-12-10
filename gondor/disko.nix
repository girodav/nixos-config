{ ... }:

{
  # The only disk: this install wipes it.
  disko.devices.disk.boot = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-faspeed_P8-128G_SCRW24030801J0257";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
