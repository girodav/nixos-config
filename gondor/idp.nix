# OIDC provider for the Incus UI: Pocket ID behind Caddy, with a wildcard Let's Encrypt cert from a DNS
# challenge (the box is LAN-only, so HTTP validation can't work). Passkeys need real HTTPS.
# Secrets (sops, see secrets.yaml): pocket-id-encryption-key and acme-dns.
{ config, ... }:

let
  zone = "giroserver.xyz"; # one wildcard certificate covers every service under it
  domain = "id.${zone}"; # its A record (DNS only, not proxied) points at gondor's LAN IP
  tls = "tls /var/lib/acme/${zone}/cert.pem /var/lib/acme/${zone}/key.pem";
in
{
  sops.secrets = {
    pocket-id-encryption-key = { };
    acme-dns = { };
  };

  services.pocket-id = {
    enable = true;
    settings = {
      APP_URL = "https://${domain}";
      TRUST_PROXY = true;
      HOST = "127.0.0.1"; # only Caddy talks to it
      PORT = 1411;
      ANALYTICS_DISABLED = true;
    };
    credentials.ENCRYPTION_KEY = config.sops.secrets.pocket-id-encryption-key.path;
  };

  security.acme = {
    acceptTerms = true;
    certs.${zone} = {
      extraDomainNames = [ "*.${zone}" ];
      dnsProvider = "cloudflare";
      environmentFile = config.sops.secrets.acme-dns.path; # CLOUDFLARE_DNS_API_TOKEN=...
      group = config.services.caddy.group;
      reloadServices = [ "caddy.service" ];
    };
  };

  # Start only once the certificate exists: the acme module creates a self-signed one first, then
  # swaps in the real one and reloads Caddy.
  systemd.services.caddy = {
    wants = [ "acme-${zone}.service" ];
    after = [ "acme-${zone}.service" ];
  };

  services.caddy = {
    enable = true;
    virtualHosts.${domain}.extraConfig = ''
      ${tls}
      reverse_proxy 127.0.0.1:1411
    '';

    # Incus UI with a trusted certificate. Caddy ends TLS, so certificate login only works directly
    # on https://rivendell:8443; OIDC works here. Incus's own certificate is self-signed, hence the skip.
    virtualHosts."incus.${zone}".extraConfig = ''
      ${tls}
      reverse_proxy https://rivendell:8443 {
        header_up Host {host} # Incus builds its OIDC redirect from the Host it receives
        transport http {
          tls_insecure_skip_verify
        }
      }
    '';
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
