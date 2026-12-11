# Every recipe takes the host first: `just deploy gondor test`, `just status rivendell`.

# Install over SSH via kexec (WIPES the boot disk in <host>/disko.nix): just install gondor root@<ip>
install host ip:
    nix run github:nix-community/nixos-anywhere -- --build-on-remote --flake .#{{host}} {{ip}}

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
