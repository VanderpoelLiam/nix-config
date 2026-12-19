{ config, lib, userConfig, ... }:
let
  cfg = config.services.lanDns;
  internalDomain = "internal.${userConfig.global.baseDomain}";

  # Every internal vhost Caddy serves here, so the records follow the services
  # this host actually runs. Plain-http ones are spelled "http://<host>".
  hosts = lib.unique (lib.filter (lib.hasSuffix ".${internalDomain}") (
    map (lib.removePrefix "http://") (lib.attrNames config.services.caddy.virtualHosts)
  ));

  # Reverse zone of the LAN's /24, e.g. 1.168.192.in-addr.arpa.
  reverseZone = lib.concatStringsSep "." (
    lib.reverseList (lib.take 3 (lib.splitString "." cfg.address))
  ) + ".in-addr.arpa";
in
{
  options.services.lanDns = {
    enable = lib.mkEnableOption "dnsmasq answering this host's internal names on the LAN";
    interface = lib.mkOption {
      type = lib.types.str;
      description = "LAN interface to listen on.";
    };
    address = lib.mkOption {
      type = lib.types.str;
      description = "This host's LAN address, which the internal names resolve to.";
    };
    router = lib.mkOption {
      type = lib.types.str;
      description = "LAN router, still asked for its own local names and reverse lookups.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.dnsmasq = {
      enable = true;
      # The host itself keeps Tailscale's resolver.
      resolveLocalQueries = false;
      settings = {
        # Only the LAN: aardvark-dns holds port 53 on the podman bridge.
        interface = cfg.interface;
        bind-dynamic = true;

        no-resolv = true;
        server = [
          "1.1.1.1"
          "9.9.9.9"
          "/home/${cfg.router}"
          "/${reverseZone}/${cfg.router}"
        ];
        domain-needed = true;
        bogus-priv = true;
        cache-size = 1000;

        address = map (host: "/${host}/${cfg.address}") hosts;
      };
    };
  };
}
