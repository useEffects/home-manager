# Identity backup and recovery

`#homelab-identity` runs Pocket ID and Vaultwarden against local PostgreSQL databases named `pocket-id` and `vaultwarden` and sends backups to homelab. Activate `#homelab-recovery` on the existing homelab to receive them; the regular `#homelab` keeps the receiver disabled. Homelab stores an encrypted Restic repository on disk; it does not apply backups to PostgreSQL.

## Configuration

Both hosts need `networking.nftables.enable = true`, and the receiver firewall must stay enabled. The default `services.identityRecovery.transport = "tailnet"` requires `services.tailscale.enable = true` and a working Headscale connection on `tailscale0`. Set `services.identityRecovery.receiverAddress` to the homelab's literal Headscale IPv4 on both hosts (`100.64.0.1` here).

For Juniper and Mayzee, set `transport = "wireguard"` and `receiverAddress = "172.29.41.2"` on both hosts. `wireguardInterface` defaults to `wg-app`; the interface and peer routes are configured separately. The sender refuses to use a fallback route, and the receiver accepts requests to its WireGuard address only from that interface. The repository is `rest:http://172.29.41.2:8000/identity/` inside WireGuard, with the same credentials and recovery procedure as on the tailnet.

Leave `port` at `8000` unless both hosts are updated. Do not expose that port through a public firewall, Azure NSG, or reverse proxy. Restrict the private route to the source with Headscale ACLs or WireGuard peer configuration.

| Host | Options under `services.identityRecovery` |
| --- | --- |
| Identity VM | `source.enable = true`; `source.passwordFile` is the runtime Restic encryption-password file; `source.environmentFile` is a root-only systemd environment file with `RESTIC_REST_USERNAME=identity` and `RESTIC_REST_PASSWORD` (the REST login password, **not** the encryption password). |
| Homelab | `receiver.enable = true`; `receiver.htpasswdFile` is a root-only runtime file with one bcrypt entry for `identity` (`htpasswd -nB identity` on an operator machine). Systemd passes it to the receiver as a credential. `receiver.dataDir` defaults to `/var/lib/restic-identity`. |

Use sops-nix or another runtime secret provider for all three files. Keep the two Restic passwords distinct, outside all backed-up paths, and out of Nix expressions and the store. The Pocket ID key must be supplied via `services.pocket-id.credentials.ENCRYPTION_KEY`. The standard NixOS app directories are included; if a runtime environment file overrides Vaultwarden's `DATA_FOLDER`, match it with `source.vaultwardenDataDir`. Its RSA keys, attachments and sends must use the standard subpaths within that directory. Keep Pocket ID uploads within its `services.pocket-id.dataDir`.

The shipped profiles read `restic-password` and `restic.env` from `/var/lib/homelab-identity/secrets/`. On homelab, create `/var/lib/identity-recovery` (`root:root`, `0700`) and provision `receiver.htpasswd` there **before** activating `#homelab-recovery`. Keep all three files `root:root`, `0600`. Initialize the repository below before starting backups.

Initialize the persistent repository **once**, on homelab, as the `restic` user. Enter the same encryption password provisioned on the identity VM:

```console
sudo -u restic restic -r /var/lib/restic-identity/identity init
```

The source uses `rest:http://100.64.0.1:8000/identity/` inside encrypted Headscale transport. The receiver requires authentication and allows the source to add, but not remove or overwrite, snapshots. On the identity VM, run a first backup and record the successful snapshot ID:

```console
sudo systemctl start restic-backups-identity.service
sudo journalctl -u restic-backups-identity.service -n 30 --no-pager
```

The persistent timer runs daily at 02:30 local time (`source.startAt`). Starting the service always requires both local dump units to succeed first. The snapshot includes only the current SQL dumps, Vaultwarden state (excluding its regenerable icon cache), Pocket ID state and the Pocket ID key paired with that snapshot. It does not include PostgreSQL's live data directory or Restic's password files. Do not run the dump units independently while a snapshot is in progress, or rotate the Pocket ID key during a backup. Database dumps are individually consistent, but live uploads and database rows are not captured in one transaction. For a planned migration, stop both writer services while taking a final backup.

## Retention and break-glass access

- Monitor timer failures, free disk space and time since the last successful snapshot. Aim for less than 24 hours of data loss; investigate when the job misses a scheduled run. Restic can report a failure **and** leave a partial snapshot. Record and restore a known-good ID rather than blindly choosing `latest`.
- There is no automatic pruning. On homelab, periodically check the local repository, copy verified snapshots to independent encrypted storage (`restic copy` to a separate repository, then disconnect it), and review a local `restic forget --keep-within 90d --dry-run` before removing old snapshots. Check that a drill-verified good snapshot stays even if newer ones are bad or forged. Never give the source credentials for pruning or for the independent copy.
- Keep the Restic encryption password, SOPS decryption keys, original Pocket ID key, a spare admin passkey, Vaultwarden master password and 2FA recovery code in an offline recovery kit. Keep direct SSH or cloud console access that does not depend on either identity app or Headscale. This module does not back up Headscale or its DNS/relay; if homelab is down, use independent access to the identity VM and recover the control plane separately.

## Restore drill on homelab

Use a known-good snapshot and the same or a newer supported PostgreSQL version. Do not run dumps from a suspected compromised source against the production cluster. Ensure the local `pocket-id` and `vaultwarden` login roles exist (`services.postgresql.ensureUsers`); they will own the drill databases. Run the following in a root shell. Stop if either `createdb` fails; for repeats, use new database names rather than reusing a database.

```sh
repo=/var/lib/restic-identity/identity
umask 077
drill=$(mktemp -d /var/tmp/identity-restore.XXXXXX)
restic -r "$repo" snapshots
snapshot=REPLACE_WITH_RECORDED_SNAPSHOT_ID
restic -r "$repo" restore "$snapshot" --target "$drill/restore" --verify
```

Check that both dumps, the Pocket ID key at `run/credentials/restic-backups-identity.service/pocket-id-encryption-key`, and Vaultwarden's `rsa_key.pem` and expected attachment/Send directories exist under `"$drill/restore"`. The SQL dumps do not create databases, switch databases, restore source roles or restore grants.

```sh
sudo -u postgres createdb --owner=pocket-id --template=template0 pocket-id-recovery
sudo -u postgres createdb --owner=vaultwarden --template=template0 vaultwarden-recovery

sudo -u postgres psql -X --set ON_ERROR_STOP=1 --single-transaction \
  --dbname=pocket-id-recovery --command='SET ROLE "pocket-id"' --file=- \
  < "$drill/restore/var/backup/identity-postgresql/pocket-id.sql"
sudo -u postgres psql -X --set ON_ERROR_STOP=1 --single-transaction \
  --dbname=vaultwarden-recovery --command='SET ROLE vaultwarden' --file=- \
  < "$drill/restore/var/backup/identity-postgresql/vaultwarden.sql"
```

List tables and check known records in both drill databases. For an app-level drill, use isolated app instances and copies of the restored data directories. Point each at its drill DB, restore the snapshot's Pocket ID encryption key via a runtime credential, and verify sign-in, vault unlock and attachment/Send download. Keep drills off production DNS; use split DNS on a test client for an origin-sensitive passkey test. Remove the drill DBs and plaintext staging data after recording the snapshot ID and result.

A fresh Pocket ID snapshot can still contain the source's active host membership. In the pinned single-replica mode, Pocket ID uses a 90-second health deadline. If the replacement reports that an instance is already running, verify that it is using the restored database, wait for the copied membership to expire, and retry without changing the database.

For a real failover, fence the old writer first. Restore into fresh databases owned by the service roles, configure the Pocket ID database URL and Vaultwarden `DATABASE_URL` to use those names, then restore each service's files into its configured state directory while it is stopped. Set ownership to the corresponding service account and load the matching Pocket ID key before starting. Keep Pocket ID's original HTTPS `APP_URL`/OIDC issuer and Vaultwarden's original HTTPS `DOMAIN` (including non-default ports); route those names to the replacement only when ready. Database restores do not migrate passkeys to a new relying-party origin. Do not start the old writer again against the same origins.
