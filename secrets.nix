let
  keys = import ./profiles/dsqr/keys.nix;
  inherit (keys) hosts;
  inherit (keys.groups) admins all;

  forHost = name: [ hosts.${name} ] ++ admins;

  forAllHosts = all;

  encryptionSecrets = builtins.listToAttrs (
    builtins.map (cluster: {
      name = cluster.file;
      value.publicKeys = cluster.publicKeys;
    }) (builtins.attrValues (import ./profiles/kubernetes/encryption-recipients.nix))
  );

  mkSecretsForHost =
    hostName: secretFiles:
    builtins.listToAttrs (
      builtins.map (path: {
        name = path;
        value.publicKeys = forHost hostName;
      }) secretFiles
    );

  mkSharedSecrets =
    secretFiles:
    builtins.listToAttrs (
      builtins.map (path: {
        name = path;
        value.publicKeys = forAllHosts;
      }) secretFiles
    );

in
mkSecretsForHost "srv-lx-apollo" [ "hosts/srv-lx-apollo/tailscale.auth-key.age" ]
// mkSecretsForHost "srv-lx-beacon" [
  "hosts/srv-lx-beacon/restic-repository.password.age"
  "hosts/srv-lx-beacon/host.password.age"
  "hosts/srv-lx-beacon/grafana.secret-key.age"
  "hosts/srv-lx-beacon/grafana.admin.password.age"
  "hosts/srv-lx-beacon/grafana.database.password.age"
  "hosts/srv-lx-beacon/tailscale.auth-key.age"
  "hosts/srv-lx-beacon/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-gateway" [
  "hosts/srv-lx-gateway/caddy-pki.secret-id.age"
  "hosts/srv-lx-gateway/cloudflared.token.age"
  "hosts/srv-lx-gateway/host.password.age"
  "hosts/srv-lx-gateway/tailscale.auth-key.age"
]
// mkSecretsForHost "srv-lx-hestia" [
  "hosts/srv-lx-hestia/frigate.password.age"
  "hosts/srv-lx-hestia/home-assistant.password.age"
  "hosts/srv-lx-hestia/home-assistant.secrets.age"
  "hosts/srv-lx-hestia/listener-pki.secret-id.age"
  "hosts/srv-lx-hestia/mqtt-frigate.password.age"
  "hosts/srv-lx-hestia/mqtt-home-assistant.password.age"
  "hosts/srv-lx-hestia/tailscale.auth-key.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-control-01" [
  "hosts/srv-lx-k8s-indigo-control-01/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-control-01/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-control-02" [
  "hosts/srv-lx-k8s-indigo-control-02/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-control-02/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-control-03" [
  "hosts/srv-lx-k8s-indigo-control-03/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-control-03/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-01" [
  "hosts/srv-lx-k8s-indigo-worker-01/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-01/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-02" [
  "hosts/srv-lx-k8s-indigo-worker-02/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-02/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-03" [
  "hosts/srv-lx-k8s-indigo-worker-03/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-03/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-04" [
  "hosts/srv-lx-k8s-indigo-worker-04/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-04/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-05" [
  "hosts/srv-lx-k8s-indigo-worker-05/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-05/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-k8s-indigo-worker-06" [
  "hosts/srv-lx-k8s-indigo-worker-06/tailscale.auth-key.age"
  "hosts/srv-lx-k8s-indigo-worker-06/telemetry-pki.secret-id.age"
]
// mkSecretsForHost "srv-lx-mailbox" [
  "hosts/srv-lx-mailbox/host.password.age"
  "hosts/srv-lx-mailbox/tailscale.auth-key.age"
  "hosts/srv-lx-mailbox/cloudflare-acme.env.age"
  "hosts/srv-lx-mailbox/stalwart-admin.secret.age"
  "hosts/srv-lx-mailbox/stalwart-me.password.age"
  "hosts/srv-lx-mailbox/stalwart-admin.password.age"
  "hosts/srv-lx-mailbox/stalwart-dkim-rsa.key.age"
  "hosts/srv-lx-mailbox/stalwart-dkim-ed25519.key.age"
]
// mkSecretsForHost "srv-lx-pantheon" [
  "hosts/srv-lx-pantheon/hermes-hoo.env.age"
  "hosts/srv-lx-pantheon/hermes-providers.env.age"
  "hosts/srv-lx-pantheon/hermes-vanilla.env.age"
  "hosts/srv-lx-pantheon/hermes-xmcp.env.age"
  "hosts/srv-lx-pantheon/tailscale.auth-key.age"
]
// mkSecretsForHost "srv-lx-khaos" [
  "hosts/srv-lx-khaos/host.password.age"
  "hosts/srv-lx-khaos/redis.password.age"
  "hosts/srv-lx-khaos/rustfs.access-key.age"
  "hosts/srv-lx-khaos/rustfs-listener-pki.secret-id.age"
  "hosts/srv-lx-khaos/rustfs.secret-key.age"
  "hosts/srv-lx-khaos/tailscale.auth-key.age"
  "hosts/srv-lx-khaos/temporal/postgres.env.age"
]
// mkSecretsForHost "srv-lx-knox" [
  "hosts/srv-lx-knox/listener-pki.secret-id.age"
  "hosts/srv-lx-knox/pgbackrest-repository.key.age"
  "hosts/srv-lx-knox/postgresql-replication.pgpass.age"
  "hosts/srv-lx-knox/tailscale.auth-key.age"
]
// mkSecretsForHost "srv-lx-vault" [
  "hosts/srv-lx-vault/tailscale.auth-key.age"
  "hosts/srv-lx-vault/vault-raft-snapshot.secret-id.age"
]
// mkSecretsForHost "srv-lx-backup" [
  "hosts/srv-lx-backup/opnsense-api.age"
  "hosts/srv-lx-backup/tailscale.auth-key.age"
]
// mkSharedSecrets [ "hosts/srv-lx-beacon/restic.password.age" ]
// encryptionSecrets
// {
  "hosts/dev-mbp-stablecore/git.config.inc.age".publicKeys = admins;
  "hosts/srv-lx-backup/pgbackrest-repository.env.age".publicKeys = [
    hosts.srv-lx-backup
    hosts.srv-lx-knox
  ]
  ++ admins;
}
