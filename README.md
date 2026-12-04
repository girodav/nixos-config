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

Pools are created by hand; datasets and their properties are declared in `rivendell/datasets.nix` and applied at boot by [disko-zfs](https://github.com/numtide/disko-zfs). It creates datasets and sets/unsets properties, and never destroys datasets (it only prints the `zfs destroy` it would run). Datasets use native ZFS mountpoints, so ZFS mounts them at boot and there are no `fileSystems` entries. Snapshots (sanoid) are declared in `rivendell/storage.nix`.

- Pools: `fast` (mirror of the two NVMe drives) and `tank`. A reinstall imports them (install step 3) and never creates them: disko only touches the boot disk. To build one from scratch: `sudo zpool create <pool> mirror /dev/disk/by-id/<disk1> /dev/disk/by-id/<disk2>`.
- Anything below `fast/incus` belongs to Incus and is ignored by disko-zfs. `nixos:*` properties (written by NixOS on the pools) are ignored too.
- **Add a dataset:** add it to `datasets.nix` with its `mountpoint`, and a sanoid entry in `storage.nix` if it needs snapshots. Preview with `just deploy dry-activate` (prints what disko-zfs would run), then `just deploy test`, then reboot to apply.
- **Careful:** disko-zfs unsets any locally set property that a declaration doesn't list. When declaring an existing dataset, check `zfs get -s local,received all <dataset>` first.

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
