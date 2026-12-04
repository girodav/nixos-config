{ pkgs, ... }:

{
  # ZFS: data pools auto-import at boot. First time on a fresh install, run
  # `zpool import -f <pool>` once so the hostid matches.
  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.extraPools = [ "fast" "tank" ];
  boot.zfs.forceImportRoot = false;
  services.zfs.autoScrub.enable = true;

  # Datasets are created by hand (see README); mounts are declared here. A dataset must have
  # `mountpoint=legacy` before systemd mounts it; nofail keeps boot going until you have switched it.
  fileSystems."/srv/data" = {
    device = "tank/data";
    fsType = "zfs";
    options = [ "nofail" ];
  };

  # Snapshots: declared here, no per-dataset ZFS properties needed.
  services.sanoid = {
    enable = true;
    templates.default = {
      hourly = 24;
      daily = 7;
      weekly = 4;
      monthly = 12;
      autosnap = true;
      autoprune = true;
    };
    datasets = {
      "fast" = { useTemplate = [ "default" ]; recursive = true; };
      "fast/incus" = { autosnap = false; autoprune = false; recursive = true; }; # Incus manages its own snapshots
      "tank/data" = { useTemplate = [ "default" ]; recursive = true; };
    };
  };

  # Alerts go to Discord (see alerts.nix).
  services.smartd.enable = true;
  environment.systemPackages = [ pkgs.smartmontools ]; # smartctl, used by `just status`
}
