# Identity recovery VM

`nixosConfigurations.homelab-identity` runs Pocket ID and Vaultwarden with
their own PostgreSQL 18 instance and HTTPS origins. It does not use the
homelab database, proxy, or DNS to serve the apps. Headscale is used for
private administration and onboarding, not for serving the apps after
public cutover.

## Azure disk and VM

Use a dedicated resource group in a different region from the homelab.
Prefer South India when the SKU and subscription allow it. The template
defaults to the resource group's region and `Standard_B2als_v2`
(2 vCPUs, 4 GiB); `location` and `vmSize` can be overridden. Any fallback
size must support x64 Gen2 boots from a SCSI OS disk.

Render `nixosConfigurations.homelab-identity.config.system.build.azureTemplate`.
Deploy in **Incremental** mode with `osDiskId` unset and `publicApps=false`
to reserve the network and static IPv4 and create a blank 64 GiB Standard SSD
LRS Gen2 disk. Attach the returned `osDiskId` to an Azure installer in the
same region. Build and install `#homelab-identity` **on Azure**, overriding
`disko.devices.disk.os.device` with the verified staging disk, not the
installer's boot disk. Disko creates a GPT EFI partition and ext4 root.
Detach the installed disk, then redeploy with the same `osDiskId` to boot it.
Keep passing that ID on subsequent deployments. Use Azure VM Run Command
for recovery if the tailnet is unavailable; never open public SSH.

## Private onboarding

Before the first boot, create these independent inputs on the installed disk:

| Path | Contents |
|---|---|
| `/home/may/.ssh/authorized_keys` | Public key for the recovery operator; directory `0700`, file `0600`, both owned by `may`. |
| `/var/lib/homelab-identity/secrets/pocket-id-encryption-key` | New Pocket ID key, e.g. from `openssl rand -base64 32`. |
| `/var/lib/homelab-identity/secrets/vaultwarden-admin-token` | Argon2 PHC hash of a new Vaultwarden admin token, from `vaultwarden hash`. |

The secrets directory must be root-owned (`0700`) and both secrets root-owned
(`0600`). Don't copy production keys, tokens, or data. Enroll this VM in
Headscale with a fresh, single-use key and `--accept-dns=false`; pass the key
as `--auth-key=file:/path/to/key` rather than putting the token into Run
Command. SSH is allowed only on the tailnet.

Set `homelab.identity.pocketIdHost` and `homelab.identity.vaultwardenHost` to
two stable DNS names before creating passkeys or configuring OIDC clients.
The default `.test` names are for a private drill. On your enrolled device,
resolve both names to the identity VM's tailnet IP and trust the Caddy root
certificate from `/var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt`
(retrieve it with `sudo` over SSH). Open `/setup` on the Pocket ID origin and
register the admin and a backup passkey. Invite your account from `/admin`
on the Vaultwarden origin, then register the invited email with the web vault.
Keep public signups disabled.

## Public cutover and backup integration

Only after both private logins work, point both public DNS A records at the
identity VM's static IPv4. Enable `homelab.identity.publicApps` in the NixOS
configuration and `publicApps=true` in ARM. Public TLS uses ACME on TCP 443
with no port 80. Both apps keep the same origins, but Caddy blocks Pocket
ID setup and Vaultwarden `/admin` in public mode. Verify both apps with the
tailnet disconnected and remove any onboarding DNS overrides. To use
Vaultwarden's admin page again, close ARM public ingress first and switch
the guest back to private mode.

This host sends encrypted backups to the `#homelab-recovery` receiver over
Headscale. Provision the [backup credentials](../../nixos/homelab-recovery/README.md)
and initialize the receiver before the first job. PostgreSQL listens on a
local socket only. Keep an independent copy of the backups outside Azure;
database dumps alone don't preserve the Pocket ID key or Vaultwarden files.

## Gatus status page

Set `homelab.identity.statusHost` to opt into Gatus. For a private drill,
use `status.homelab-identity.test` with the same DNS override and Caddy root
certificate as the other apps. For public HTTPS, give it a separate public
hostname on the same VPS. Nothing listens publicly on the Gatus backend port.

Gatus uses the Catppuccin palette and owns a separate database in the local
PostgreSQL instance. Its dashboard shows Gatus, Pocket ID, and Vaultwarden
without displaying backend URLs. Check the public status URL from another
machine as well: Gatus cannot alert about its own host going down.
