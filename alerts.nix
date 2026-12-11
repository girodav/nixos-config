# Pushover alerts. The app token and user key are the sops secret `pushover`
# (line 1 = app token, line 2 = user key), see README.
{ config, lib, pkgs, ... }:

let
  # Reads a mail-style message on stdin ("-s subject" optional) and sends it through Pushover.
  # Plugs into smartd and ZED, which think they are talking to a mailer. No secret file: silently does nothing.
  # The secrets go through curl's config on stdin so they never show up in `ps`.
  alert = pkgs.writeShellScriptBin "alert" ''
    subject=""
    while getopts "s:i:" o; do [ "$o" = s ] && subject=$OPTARG; done
    body=$(cat)
    [ -n "$body" ] || body="(no details)"
    { read -r app; read -r user; } 2>/dev/null < ${config.sops.secrets.pushover.path} || exit 0
    title="${config.networking.hostName}: $subject"
    printf 'data-urlencode = "token=%s"\ndata-urlencode = "user=%s"\n' "$app" "$user" \
      | ${pkgs.curl}/bin/curl -fsS --max-time 10 --config - \
        --data-urlencode "title=$(printf '%.250s' "$title")" \
        --data-urlencode "message=$(printf '%.1000s' "$body")" \
        https://api.pushover.net/1/messages.json >/dev/null || true
  '';
  alertBin = "${alert}/bin/alert";

  # Failed-unit alert: includes the last journal lines of the unit.
  alertUnit = pkgs.writeShellScript "alert-unit" ''
    ${pkgs.systemd}/bin/journalctl -u "$1" -n 8 --no-pager -o cat | ${alertBin} -s "unit $1 failed"
  '';

  # Only units that exist on this host: a stub unit with just an OnFailure= would be broken.
  watched = [ "nixos-upgrade" ]
    ++ lib.optional config.services.sanoid.enable "sanoid"
    ++ lib.optional config.services.zfs.autoScrub.enable "zfs-scrub"
    ++ lib.optional config.services.smartd.enable "smartd";
in
{
  sops.secrets.pushover = { };

  environment.systemPackages = [ alert ];

  systemd.services = {
    "alert-failure@".serviceConfig = {
      Type = "oneshot";
      ExecStart = "${alertUnit} %i";
    };
  } // lib.genAttrs watched (_: {
    onFailure = [ "alert-failure@%n.service" ];
  });

  # Drive problems.
  services.smartd.notifications.mail = {
    enable = true;
    recipient = "root"; # ignored by alert
    mailer = alertBin;
  };

  # ZFS events (degraded pool, scrub finished with errors, ...): the stock zedlets mail through this.
  services.zfs.zed.settings = {
    ZED_EMAIL_ADDR = [ "root" ];
    ZED_EMAIL_PROG = alertBin;
  };
}
