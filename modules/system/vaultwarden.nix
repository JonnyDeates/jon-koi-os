{ config, lib, ... }:

{
  config = lib.mkIf config.jonkoi.vaultwarden.enable {
    services.vaultwarden = {
      enable = true;
      dbBackend = "sqlite";
      # Nightly sqlite backup + attachments/keys copy (vaultwarden's own backup job).
      backupDir = "/var/backup/vaultwarden";
      config = {
        DOMAIN = "https://localhost";
        # The account exists; nobody else should be able to register on this instance.
        SIGNUPS_ALLOWED = false;
        ROCKET_ADDRESS = "127.0.0.1";
        ROCKET_PORT = 8222;
        WEB_VAULT_ENABLED = true;
        LOG_LEVEL = "warn";
      };
    };

    services.caddy = {
      enable = true;
      virtualHosts."localhost".extraConfig = ''
        bind 127.0.0.1
        tls internal
        reverse_proxy 127.0.0.1:8222
      '';
    };
  };
}
