# OIDC provider for the Incus UI: Pocket ID behind Caddy, with a Let's Encrypt cert from a DNS
# challenge (the box is LAN-only, so HTTP validation can't work). Passkeys need real HTTPS.
# Secrets (sops, see secrets.yaml): pocket-id-encryption-key and acme-dns.
{ config, ... }:

let
  domain = "id.example.com"; # CHANGE: a name you own; its A record points at gondor's LAN IP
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
    certs.${domain} = {
      dnsProvider = "cloudflare"; # CHANGE if your DNS is elsewhere (any lego provider)
      environmentFile = config.sops.secrets.acme-dns.path; # CLOUDFLARE_DNS_API_TOKEN=...
      group = config.services.caddy.group;
      reloadServices = [ "caddy.service" ];
    };
  };

  services.caddy = {
    enable = true;
    virtualHosts.${domain}.extraConfig = ''
      tls /var/lib/acme/${domain}/cert.pem /var/lib/acme/${domain}/key.pem
      reverse_proxy 127.0.0.1:1411
    '';
  };

  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
