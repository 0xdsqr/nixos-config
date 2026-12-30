# ha.home.arpa and frigate.home.arpa: the gateway forwards them here, and nginx
# passes them to the app over loopback.
_:
let
  certificate = {
    directory = "/var/lib/nginx-tls";
    certificateFile = "/var/lib/nginx-tls/certificate.pem";
    privateKeyFile = "/var/lib/nginx-tls/private-key.pem";
  };

  proxyTo = port: {
    onlySSL = true;
    sslCertificate = certificate.certificateFile;
    sslCertificateKey = certificate.privateKeyFile;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
      # Home Assistant refuses X-Forwarded-For unless a proxy is trusted in its
      # own storage, so it is left out.
      extraConfig = ''
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For "";
        proxy_buffering off;
        client_max_body_size 0;
      '';
    };
  };
in
{
  allowedUnfreePackageNames = [ "vault-bin" ];

  dsqr.nixos.vaultCertificates.hestia = {
    roleId = "42949aa5-0aea-4d27-ae7b-140387493c46";
    secretIdAgeFile = ./listener-pki.secret-id.age;
    issuePath = "pki_int/issue/hestia-listener";
    commonName = "hestia.service.home.arpa";
    inherit (certificate) directory certificateFile privateKeyFile;
    owner = "nginx";
    group = "nginx";
    reloadUnit = "nginx.service";
  };

  services.nginx.virtualHosts = {
    "ha.home.arpa" = proxyTo 8123;
    "frigate.home.arpa" = proxyTo 80;
  };

  networking.firewall.extraInputRules = ''
    ip saddr 10.10.60.100/32 tcp dport 443 accept
  '';
}
