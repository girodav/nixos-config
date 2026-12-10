# NixOS config

NixOS config for my home servers:

- `rivendell`: all-in-one NAS, container and experiment server.
- `gondor`: N100 mini PC, one disk, only SSH access for now (`gondor/`).

Shared bits (SSH, the `girodav` user, nix settings) are in `common.nix`. The `just` recipes target `rivendell` by default; use `just --set host gondor deploy` (or `install`, `dry`, `status`) for another host.

## Install (kexec via nixos-anywhere)

1. Check the boot disk in `rivendell/disko.nix`. **This wipes that disk only.**
2. Boot any Linux with root SSH, then:

   ```bash
   just install root@<ip>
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

## Login for the Incus UI (gondor)

`gondor/idp.nix` runs [Pocket ID](https://pocket-id.org) (passkey-only OIDC provider) behind Caddy. Passkeys need real HTTPS, so set `domain` in that file to a name you own, point its A record at gondor's LAN IP, and change `dnsProvider` if your DNS isn't Cloudflare (the certificate comes from a DNS challenge; the box isn't reachable from the internet).

Secrets are created by hand on gondor (lost on a fresh install):

```bash
sudo install -d -m 700 /var/lib/secrets
openssl rand -base64 32 | sudo install -m 0400 -o root /dev/stdin /var/lib/secrets/pocket-id-encryption-key
sudo install -m 0400 -o root /dev/stdin /var/lib/secrets/acme-dns   # CLOUDFLARE_DNS_API_TOKEN=<token>, then Ctrl-D
```

After deploying, open `https://<domain>/setup` to create your admin passkey, add an OIDC client for Incus (callback URL: `https://rivendell:8443/oidc/callback`; check Incus's OIDC docs for the exact value), then on rivendell:

```bash
incus config set oidc.issuer=https://<domain> oidc.client.id=<client id> oidc.audience=<client id>
```

Your existing Incus client certificate keeps working, so a down gondor does not lock you out.

## Day to day

Run `just` to list the commands (`deploy`, `dry`, `status`).

Roll back from the boot menu, with `sudo nixos-rebuild switch --rollback`, or by reverting the commit on `main`.

## Alerts (Pushover)

`rivendell/alerts.nix` sends drive problems (smartd), ZFS events and failed units (`nixos-upgrade`, `sanoid`, `zfs-scrub`, `smartd`) through Pushover. The app token and your user key are secrets and are not in this repo. Create them by hand on the host (lost on a fresh install):

```bash
sudo install -m 0400 -o root /dev/stdin /etc/pushover   # line 1: app token, line 2: user key, then Ctrl-D
echo test | sudo alert -s "alert test"                   # check it arrives
```

Without the file, alerts silently do nothing.
