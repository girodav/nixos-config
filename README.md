# NixOS config

NixOS config for `rivendell`, my all-in-one NAS, container and experiment home server.

## Install (kexec via nixos-anywhere)

1. Check the boot disk in `rivendell/disko.nix`. **This wipes that disk only.**
2. Boot any Linux with root SSH, then:

   ```bash
   just install root@<ip>
   ```

3. After first boot, import the existing pools once so the hostid matches: `sudo zpool import -f fast` and `sudo zpool import -f tank`.
4. Create the Incus dataset if it doesn't exist: `sudo zfs create fast/incus`.

## ZFS

Pools and datasets are created by hand and live in the pools themselves (properties included), so a reinstall only needs the import in step 3. NixOS imports the pools at boot (`boot.zfs.extraPools`) and ZFS mounts the datasets natively, so there are no `fileSystems` entries. Scrubs, snapshots (sanoid) and alerts are declared in `rivendell/storage.nix`.

- Pools: `fast` (mirror of the two NVMe drives) and `tank`. A reinstall never creates them: disko only touches the boot disk. From scratch: `sudo zpool create -o ashift=12 <pool> mirror /dev/disk/by-id/<disk1> /dev/disk/by-id/<disk2>`.
- Current datasets (recreate with these if a pool is rebuilt):

  ```bash
  sudo zfs set compression=zstd atime=off xattr=sa acltype=posix fast tank
  sudo zfs create -o mountpoint=legacy fast/incus   # Incus manages everything below it
  sudo zfs create -o mountpoint=/srv/data tank/data
  ```

- **Add a dataset:** `sudo zfs create -o mountpoint=/srv/<name> tank/<name>`, add it to the list above, and add a sanoid entry in `storage.nix` if it needs snapshots (sanoid alerts if a listed dataset doesn't exist).
- Check the real state with `zfs get -s local,received all <dataset>`.

## Day to day

Run `just` to list the commands (`deploy`, `dry`, `status`).

Roll back from the boot menu, with `sudo nixos-rebuild switch --rollback`, or by reverting the commit on `main`.

## Alerts (Discord)

`rivendell/alerts.nix` posts drive problems (smartd), ZFS events and failed units (`nixos-upgrade`, `sanoid`, `zfs-scrub`, `smartd`) to a Discord webhook. The webhook URL is the secret and is not in this repo. Create it by hand on the host (lost on a fresh install):

```bash
sudo install -m 0400 -o root /dev/stdin /etc/discord-webhook   # paste the URL, then Ctrl-D
echo test | sudo alert-discord -s "alert test"                  # check it arrives
```

Without the file, alerts silently do nothing.
