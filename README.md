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

`rivendell/samba.nix` shares `/tank/data` as `\\rivendell\data` (macOS: it shows in Finder's Network sidebar via Avahi, or Cmd-K `smb://rivendell.local/data`). Only `girodav` can connect, no guests. The Samba password is the `samba-girodav` secret (see Secrets) and is loaded into Samba's database at boot. Once, after the first mount: `sudo chown girodav: /tank/data` (ownership is stored in the dataset).

## Login for the Incus UI (gondor)

`gondor/idp.nix` runs [Pocket ID](https://pocket-id.org) (passkey-only OIDC provider) at `https://id.giroserver.xyz` behind Caddy. Passkeys need real HTTPS, so it gets a wildcard certificate for `*.giroserver.xyz` from Let's Encrypt through a Cloudflare DNS challenge (the box isn't reachable from the internet). Any later service under that name can reuse the same certificate by adding a Caddy virtual host.

In Cloudflare: add an `A` record `id` pointing at gondor's LAN IP (**DNS only**, not proxied), and create an API token with `Zone:DNS:Edit` and `Zone:Zone:Read` for the `giroserver.xyz` zone.

Secrets are in `secrets.yaml` (see Secrets): `pocket-id-encryption-key` (already generated) and `acme-dns` (replace the placeholder with `CLOUDFLARE_DNS_API_TOKEN=<token>` using `just secrets`).

After deploying, open `https://id.giroserver.xyz/setup` to create your admin passkey, and add a second passkey on another device (a passkey in 1Password plus one that isn't, so one failure can't lock you out).

Then add an OIDC client for Incus in Pocket ID. **Set its client ID to `incus`**: the matching `oidc.*` settings are already in `rivendell/incus.nix`, so a recreated client works without touching Incus.

- **Public client** (no secret, PKCE): Incus sends an empty client secret.
- **Callback URLs:** Incus builds the redirect as `https://<host as typed in the browser>/oidc/callback`, so register `https://incus.giroserver.xyz/oidc/callback` (the way in, through Caddy on gondor). The direct `https://rivendell:8443` address isn't registered: OIDC login can't work without gondor anyway, and the CLI's device flow needs no callback.
- **Restrict it to your user or a group.** Without an authorization backend (OpenFGA) every user who can log in through this client gets full admin on Incus.
- The CLI (`incus remote add`) uses the device flow; Pocket ID advertises the device-code grant, but it hasn't been tested here.

The Incus UI is at `https://incus.giroserver.xyz`: Caddy on gondor proxies it to `https://rivendell:8443` and skips verifying Incus's self-signed certificate on that LAN hop. It needs a DNS record for `incus.giroserver.xyz` pointing at gondor (a wildcard `*` A record covers every future service) and gondor must resolve `rivendell` (check `getent hosts rivendell` on gondor; otherwise put rivendell's reserved LAN IP in `idp.nix`). Client-certificate login (the CLI) doesn't pass through the proxy, so keep using `https://rivendell:8443` for that. Deploy gondor and rivendell, then log in from the UI.

If login fails with an audience error, `oidc.audience` in `incus.nix` is the first thing to change.

Your existing Incus client certificate keeps working, so a down gondor does not lock you out.

## Day to day

Run `just` to list the commands (`deploy`, `dry`, `status`).

Roll back from the boot menu, with `sudo nixos-rebuild switch --rollback`, or by reverting the commit on `main`.

## Alerts (Pushover)

`alerts.nix` is shared by every host and sends failed units through Pushover: `nixos-upgrade` everywhere, plus `sanoid`, `zfs-scrub`, `smartd` and ZFS events on rivendell. It uses the `pushover` secret (line 1: app token, line 2: user key). Check it with `echo test | sudo alert -s "alert test"`. Without the secret, alerts silently do nothing.

## Secrets

Secrets are encrypted in `secrets.yaml` ([sops](https://github.com/getsops/sops) + age), so they live in git. One age key encrypts everything (`.sops.yaml`); its private half (a post-quantum ML-KEM-768 + X25519 age key) is in `~/.config/sops/age/keys.txt` and on every host in `/var/lib/sops-nix/key.txt`. Hosts decrypt at activation into `/run/secrets`.

- **The one thing to back up:** `~/.config/sops/age/keys.txt` (put it in 1Password). The secret values themselves don't need a backup: if the key is ever lost, make a new one, re-enter the secrets (`just secrets`) and redeploy.
- **Add or change a secret:** `just secrets`, then declare it where it is used (`sops.secrets.<name> = { };`, read it from `config.sops.secrets.<name>.path`).
- **Reinstall:** `just install <host> root@<ip>` puts the key on the new system, nothing to enter by hand.
- **A host installed before sops:** run `just sops-key <host>` **before** merging or deploying the sops change, otherwise the host can't decrypt and its secrets are missing (alerts silent, Samba password unset).
- The values in `secrets.yaml` start as placeholders: run `just secrets` and enter the real ones before deploying.

