# Juniper edge

Import `hosts/juniper` alongside the host's network, firewall, and hardware
configuration and the pinned Catppuccin NixOS module. Juniper terminates HTTPS
and runs Pocket ID, Vaultwarden, and Gatus on loopback with separate databases
on a local PostgreSQL socket. The other six hostnames proxy over `wg-app` to
Mayzee's HTTP listener at `172.29.41.2:8080`, preserving the Host and path.
Media UDP forwarding is separate.

## DNS, TLS, and onboarding

Set `homelab.juniper.appHosts` explicitly before onboarding so Pocket ID
passkeys and Vaultwarden clients keep the same HTTPS origins after cutover:

```nix
homelab.juniper = {
  appHosts = {
    pocket-id = "pocket-id.example.org";
    vaultwarden = "vaultwarden.example.org";
    status = "status.example.org";
    immich = "immich.example.org";
    gitea = "gitea.example.org";
    jellyfin = "jellyfin.example.org";
    navidrome = "navidrome.example.org";
    publish = "publish.example.org";
    watch = "watch.example.org";
  };
  adminClientAddresses = [ "172.29.43.2" ];
};
```

Use the same six proxied names in Mayzee's `services.mayzee.hostnames`. The
default names end in `homelab.test` and are for a private lab.

With `publicHttps` off (the default), resolve the names privately to Juniper's
admin WireGuard address and trust its Caddy local CA on the operator device.
Only the explicitly listed peers on `wg-edge-admin` and local loopback have
app access. Register the Pocket ID admin and a spare passkey at `/setup`.
Use Vaultwarden `/admin` to invite the first account; open signup stays off.

After onboarding, point the public DNS names at Juniper and set
`homelab.juniper.publicHttps = true`. Caddy uses ACME TLS-ALPN-01 on TCP 443
without HTTP or HTTP/3 listeners. `services.caddy.acmeCA` can select a staging
CA. Pocket ID setup and Vaultwarden admin paths remain restricted to the
allowlisted admin peers and loopback. The allowlist uses the direct socket
peer, not a forwarded client header. Fail2ban uses Vaultwarden's password
failure log with a client address set by Caddy, and bans only HTTPS traffic.

## Runtime credentials and recovery

Provision `/var/lib/homelab-secrets` as `root:root` mode `0700` and these
files as `root:root` mode `0600`, before starting their services:

| File | Contents |
| --- | --- |
| `pocket-id-encryption-key` | Pocket ID encryption key; keep the same key when migrating existing data. |
| `vaultwarden-admin-token` | Vaultwarden Argon2 PHC admin token hash. |
| `restic-password` | Restic repository encryption password. |
| `restic.env` | `RESTIC_REST_USERNAME=identity` and `RESTIC_REST_PASSWORD` for the append-only receiver. |
| `gatus.env` | `GATUS_GITEA_TOKEN` with `read:repository` scope, only when authenticated status checks are configured. |

Backups reuse the shared [identity recovery module](../../nixos/homelab-recovery/README.md)
with `transport = "wireguard"`. The sender initializes the authenticated
repository on its first run. The snapshot includes both app database dumps,
their state, and the Pocket ID key; it does not include Gatus history. Keep
the receiver mount, authentication, and restore procedure independent of
the public proxy.

## Status checks

The public dashboard separates Juniper services, Mayzee services, and
Aprilia's on-demand work. The probe locations and network errors are not
published, including in the status API.

Set `homelab.juniper.status.actionsRepository = "homelab/home-manager"` to
check the last completed `nixos-build.yml` and `immich-ml.yml` runs on `main`
through Gitea. An API failure or non-successful completed run is unhealthy. A queued
or never-run workflow is not a failure and cannot hide a previous failed
completed run. On-demand results have no age limit. Without the token-backed
checks, the Aprilia group reports Gitea API reachability only.

For worker state, set `status.runnerIds` to the registered names and IDs
from `GET /api/v1/repos/{owner}/{repo}/actions/runners`. The repository-level
runner reads require repository manager access but work with a read-only
token; do not grant instance-admin or repository write scope. Gatus shows
online/offline and the disabled flag without treating parked workers as an
outage. It verifies the name so that a missing or replaced runner doesn't
silently report another runner's state. Update the ID after re-registration.
