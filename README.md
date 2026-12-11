# NixOS config

NixOS config for my home servers:

- `rivendell`: all-in-one NAS, container and experiment server.
- `gondor`: N100 mini PC, one disk, only SSH access for now (`gondor/`).

Shared bits (SSH, the `girodav` user, nix settings) are in `common.nix`. Every `just` recipe takes the host first: `just deploy gondor`, `just deploy rivendell test`, `just dry gondor`, `just status rivendell`, `just install gondor root@<ip>`.

## Install (kexec via nixos-anywhere)

1. Check the boot disk in `rivendell/disko.nix`. **This wipes that disk only.**
2. Boot any Linux with root SSH, then:

   ```bash
   just install <host> root@<ip>
   ```

3. After first boot, import the existing pools once so the hostid matches: `sudo zpool import -f fast` and `sudo zpool import -f tank`. (On a fresh install this has to be done by hand: until then boot-time units that need the pools fail once.)
4. Create the Incus dataset if it doesn't exist (`sudo zfs create -o mountpoint=legacy fast/incus`), then re-run the Incus preseed, which failed at boot because `fast` wasn't imported yet: `sudo systemctl restart incus-preseed`.
5. If a pool still doesn't import or a deploy fails with a ZFS key error, look for datasets left over from a previous system (e.g. TrueNAS) with `zfs get -r -t filesystem,volume -o name,property,value encryption,keystatus,keylocation fast tank` and remove the ones you don't need.
6. Another system that imported the pool may have reset dataset properties. After any such detour, check `zfs get -r -s local,received mountpoint fast tank` before deploying.
7. Recreate the secrets (see Alerts and Samba): `/etc/pushover` and the Samba password.

## ZFS

Pools and datasets are created by hand and live in the pools themselves (properties included), so a reinstall only needs the import in step 3. NixOS imports the pools at boot (`boot.zfs.extraPools`) and ZFS mounts the datasets natively, so there are no `fileSystems` entries. Scrubs, snapshots (sanoid) and alerts are declared in `rivendell/storage.nix`.

- Pools: `fast` (mirror of the two NVMe drives) and `tank`. A reinstall never creates them: disko only touches the boot disk. From scratch: `sudo zpool create -o ashift=12 <pool> mirror /dev/disk/by-id/<disk1> /dev/disk/by-id/<disk2>`.
- Current datasets (recreate with these if a pool is rebuilt):

  ```bash
  sudo zfs set compression=zstd atime=off xattr=sa acltype=posix fast tank
  sudo zfs create -o mountpoint=legacy fast/incus   # Incus manages everything below it
  sudo zfs create tank/data
  ```

- **Add a dataset:** `sudo zfs create tank/<name>`, add it to the list above, and add a sanoid entry in `storage.nix` if it needs snapshots (sanoid alerts if a listed dataset doesn't exist).
- Check the real state with `zfs get -s local,received all <dataset>`.

## Samba

`rivendell/samba.nix` shares `/tank/data` (`tank/data`) as `\\rivendell\data` (macOS: it shows in Finder's Network sidebar via Avahi, or Cmd-K `smb://rivendell.local/data`). Only `girodav` can connect, no guests. The Samba password is separate from the login password and lives in Samba's database, so set it by hand (lost on a fresh install):

```bash
sudo smbpasswd -a girodav
sudo chown girodav: /tank/data   # once; ownership is stored in the dataset
```

## Day to day

Run `just` to list the commands (`deploy`, `dry`, `status`).

Roll back from the boot menu, with `sudo nixos-rebuild switch --rollback`, or by reverting the commit on `main`.

## Alerts (Pushover)

`alerts.nix` is shared by every host and sends failed units through Pushover: `nixos-upgrade` everywhere, plus `sanoid`, `zfs-scrub`, `smartd` and ZFS events on rivendell. The app token and your user key are secrets and are not in this repo. Create them by hand on **each host** (lost on a fresh install):

```bash
sudo install -m 0400 -o root /dev/stdin /etc/pushover   # line 1: app token, line 2: user key, then Ctrl-D
echo test | sudo alert -s "alert test"                   # check it arrives
```

Without the file, alerts silently do nothing.
