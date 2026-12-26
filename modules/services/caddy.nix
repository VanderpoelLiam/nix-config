{ config, lib, userConfig, ... }:
let
  cfg = config.services.caddy;
in
{
  config = lib.mkIf cfg.enable {
    # Declare the Cloudflare API token secret
    sops.secrets.cloudflare_api_token = {};

    # Create environment file with proper format for ACME
    sops.templates."cloudflare-dns.env".content = ''
      CLOUDFLARE_DNS_API_TOKEN=${config.sops.placeholder.cloudflare_api_token}
    '';

    # Configure ACME for wildcard certificate using Cloudflare DNS-01 challenge
    security.acme = {
      acceptTerms = true;
      defaults.email = userConfig.global.gitEmail;

      certs."${userConfig.global.baseDomain}" = {
        group = config.services.caddy.group;
        domain = "*.internal.${userConfig.global.baseDomain}";
        extraDomainNames = [ "internal.${userConfig.global.baseDomain}" ];
        dnsProvider = "cloudflare";
        dnsResolver = "1.1.1.1:53";
        environmentFile = config.sops.templates."cloudflare-dns.env".path;
      };
    };

    # Unknown names get the fish 404 instead of a blank page.
    services.caddy.virtualHosts.":443" = {
      useACMEHost = userConfig.global.baseDomain;
      extraConfig = ''
        root * ${./not-found}
        rewrite * /404.html
        file_server {
          status 404
        }
      '';
    };
  };
}
