# ZFS datasets and their properties, applied at boot by disko-zfs (numtide/disko-zfs).
# It only creates datasets and sets/unsets properties; it never destroys datasets.
# Pools themselves are created by hand (see README).
{ ... }:

let
  # Properties set on both pools at creation; the datasets below inherit them.
  pool = mountpoint: {
    inherit mountpoint;
    compression = "off";
    atime = "off";
    aclmode = "discard";
    aclinherit = "discard";
    xattr = "sa";
    acltype = "posix";
  };
in
{
  disko.zfs = {
    enable = true;
    settings = {
      # Incus creates and manages everything below fast/incus; NixOS writes nixos:shutdown-time on the pools.
      ignoredDatasets = [ "fast/incus/*" ];
      ignoredProperties = [ "nixos:*" ];

      datasets = {
        "fast".properties = pool "/fast";
        "fast/incus".properties.mountpoint = "legacy"; # Incus mounts its datasets itself

        "tank".properties = pool "/tank";
        "tank/data".properties.mountpoint = "/srv/data"; # ZFS mounts it itself at boot
      };
    };
  };
}
