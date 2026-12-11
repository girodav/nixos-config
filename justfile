# Every recipe takes the host first: `just deploy gondor test`, `just status rivendell`.

# Install over SSH via kexec (WIPES the boot disk in <host>/disko.nix), with the sops age key: just install gondor root@<ip>
install host ip:
    #!/usr/bin/env bash
    set -euo pipefail
    d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
    mkdir -p "$d/var/lib/sops-nix"; cp ~/.config/sops/age/keys.txt "$d/var/lib/sops-nix/key.txt"; chmod 600 "$d/var/lib/sops-nix/key.txt"
    nix run github:nix-community/nixos-anywhere -- --build-on-remote --extra-files "$d" --flake .#{{host}} {{ip}}

# Once per host that was installed before sops: put the age key there (before deploying the sops config)
sops-key host:
    ssh girodav@{{host}} 'sudo install -d -m 700 /var/lib/sops-nix && sudo install -m 600 /dev/stdin /var/lib/sops-nix/key.txt' < ~/.config/sops/age/keys.txt

# Edit the encrypted secrets (sops looks elsewhere on macOS, so name the key file)
secrets:
    #!/usr/bin/env bash
    export SOPS_AGE_KEY_FILE=~/.config/sops/age/keys.txt
    exec nix run nixpkgs#sops -- secrets.yaml

# Build and activate on the host: `just deploy gondor` (switch) or `just deploy gondor test` (reboot rolls back)
deploy host op="switch":
    nix run nixpkgs#nixos-rebuild -- {{op}} --flake .#{{host}} --target-host girodav@{{host}} --build-host girodav@{{host}} --elevate=sudo

# Dry build (check for errors)
dry host:
    nix run nixpkgs#nixos-rebuild -- dry-build --flake .#{{host}}

# Quick health check: pools, failed units, auto-upgrade, pending reboot, drive SMART status (written for rivendell)
status host:
    #!/usr/bin/env bash
    ssh girodav@{{host}} bash -s <<'EOF'
    echo "== pools"; zpool status -x
    echo "== failed units"; systemctl --failed --no-legend
    echo "== auto-upgrade"
    systemctl show nixos-upgrade -p Result
    systemctl list-timers nixos-upgrade --no-legend
    journalctl -u nixos-upgrade -n 6 --no-pager -o short-iso | grep -v Consumed
    echo "== generation"; readlink /run/current-system
    [ "$(readlink /run/booted-system/kernel)" = "$(readlink /run/current-system/kernel)" ] || echo "reboot needed: kernel changed since boot"
    echo "== smart"
    for d in $(sudo smartctl --scan | cut -d' ' -f1); do sudo smartctl -H $d | grep -E "overall|result" | sed "s|^|$d: |"; done
    EOF
