# Mayzee applications

Import `apps.nix` and enable `services.mayzee`. Set `services.mayzee.hostnames`
(`immich`, `gitea`, `jellyfin`, `navidrome`, `publish` and `watch`) to the names
Juniper terminates TLS for. The default names use `*.homelab.test`. Juniper must
preserve the Host and forwarded HTTPS headers to `172.29.41.2:8080` over
`wg-app`. The app backend only accepts HTTP from Juniper's `172.29.41.1`.
Set `services.mayzee.rewind.iceHosts` to Juniper's public IPv4 and forward UDP
8189 from Juniper to Mayzee over `wg-app`. Only the proxy can see the raw WHIP
and HLS backends; the publisher still needs its password.

Set `services.mayzee.lanInterface` if the lab NIC is not `eth0`. Pi-hole DNS
(TCP/UDP 53) and its dashboard (HTTP 8081) are available to the lab subnet at
`10.76.0.4` and to the admin peer (`172.29.42.3`) at `172.29.42.2` over
`wg-admin`. There is no public Pi-hole route. Before exposing them to users,
finish Jellyfin and Navidrome onboarding using an admin SSH tunnel to
`127.0.0.1:8096` and `127.0.0.1:4533` respectively: first-admin endpoints are
blocked on the public proxy. Jellyfin libraries and Navidrome music live under
`services.mayzee.mediaRoot` (default `/srv/media`). Mayzee verifies a Jellyfin
session before forwarding media routes, including for native players that use
an `api_key` playback URL. Keep the Jellyfin backend private; only the proxy
enforces this check on Jellyfin's otherwise anonymous stream routes.

Provision root-owned, mode `0600` files in `/var/lib/homelab-secrets` before
activating Mayzee. Set `services.mayzee.secretsDirectory` to use another
location. The admin passwords must be at least 16 printable characters. Never
put these secrets in Nix, Git or Gitea Actions.

| File | Contents |
| --- | --- |
| `immich-admin-password` | Initial Immich admin password; set `services.mayzee.immichAdmin.email`. |
| `immich-lease-token` | Shared Aprilia lease token, 32-128 base64url characters. |
| `gitea-admin-password` | Password of the Gitea bootstrap admin; set `services.mayzee.gitea.adminEmail`. |
| `pihole.env` | `FTLCONF_webserver_api_password=<password>` |
| `rewind-publisher.env` | `MTX_AUTHINTERNALUSERS_0_PASS=<password>`; use 32-128 base64url characters. |
| `restic-identity-htpasswd` | Bcrypt htpasswd entry for `identity`, if enabling the Juniper receiver. |
| `restic-mayzee-password` | Local Restic repository encryption password, if enabling local backup. |

## Gitea and Aprilia

`mayzee-gitea-bootstrap.service` creates the initial owner and empty private
`homelab/home-manager` repository. It enables Actions, disables pull requests
for that repo, and only allows its owner to push to protected `main` (without
force push or deploy keys). Seed reviewed `main` from this repository. Keep
all write access trusted, including branches and tags; a workflow condition
alone is not a security boundary for host-mode runners. Do not attach these
runners at the instance or organization level. The owner can fetch each
repo-scoped registration token using `POST
/api/v1/repos/homelab/home-manager/actions/runners/registration-token`; pass
the raw token through the respective Aprilia systemd credential file. Aprilia
uses `https://<gitea-host>/`, not Mayzee's backend port.

## Immich queue

The Mayzee gate starts with `smartSearch`, `faceDetection`, `facialRecognition`
and `ocr` paused. It reapplies BullMQ's persisted global pause before Immich
starts, including after Redis or gate failure. The local Redis instance uses
AOF and has no backlog limit configured. Uploads and non-ML queues continue
without Aprilia. A paused queue does not cancel already-running jobs.

Only Aprilia (`10.76.0.5`) can call `http://10.76.0.4:8090/lease`. Use the
shared bearer token and a unique `{"id":"<run-id>"}` body with `PUT` to obtain or
renew a 30-second lease. The holder's `DELETE` with the same body acknowledges
that all four queues are paused. Another holder receives `409`. The queue can
run only while the lease is valid and Aprilia returns `pong` from port 3003
`/ping`. Definite health loss closes the gate before lease expiry. Probe timeouts
get up to ten seconds from the last healthy response on an already-running
lease, so cold model loading doesn't interrupt jobs; they cannot open a lease.
`GET`
reports `id`, `paused`, `pending`, `active`, `failed` and `interrupted`; `503`
means no reliable snapshot. `failed` combines BullMQ failures and Immich's
handler error telemetry, since Immich 3.4.3 can catch the error before BullMQ
sees it. `interrupted` flags a gate closure during in-flight work. Review
`mayzee-immich-queue` and `immich-server` journals after either count rises;
the gate doesn't retry or discard jobs. Never give Aprilia an Immich API key.

## Backups

Also import `backup.nix`. Enable `services.mayzee.backup.receiver.enable`
with Juniper's WireGuard recovery profile. It listens on
`172.29.41.2:8000` and uses the existing append-only `/identity/` repository
contract. Juniper initializes the repository on its first backup. Use the
shared recovery runbook for restores.

Enable `services.mayzee.backup.enable` after provisioning its password and a
dedicated disk with space for the application data. Set
`services.mayzee.backup.repository` to a path on that disk. The timer creates
fresh Immich/Gitea PostgreSQL dumps, then stores them with Immich originals,
Gitea state/repos and `/srv/media` in the encrypted Restic repository. It
excludes reproducible Immich thumbnails/transcodes, the live Redis queue,
SQLite-backed app state, and the rolling DVR cache. Treat this as a local
copy, not off-site disaster recovery. Stop writes for a coordinated
database/filesystem recovery point if one is required.
