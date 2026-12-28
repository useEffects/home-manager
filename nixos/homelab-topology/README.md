# Three-host homelab rehearsal

Juniper (`june`) is the HTTPS edge and holds Pocket ID, Vaultwarden and
PostgreSQL-backed Gatus. Mayzee (`may`) hosts the private applications and
the append-only identity backup receiver. Aprilia (`aprilia`) runs the Nix
builds and serves Immich ML to Mayzee on their shared LAN.

The Azure rehearsal uses **two unpeered VNets**. Only Juniper has a public IP.
An IPv4 Private Link endpoint delivers WireGuard UDP from the home VNet
to Juniper's internal load balancer. Both private hosts get declared internet
egress through that tunnel; Azure's implicit outbound access is disabled.
This Private Link transport is rehearsal-specific. A real home uses the
public WireGuard endpoint and home-initiated keepalives instead.

The edge terminates application HTTPS and forwards it over `wg-app`, along
with camera UDP. Admin traffic uses separate WireGuard peers: Juniper forwards
Mayzee's encrypted admin datagrams but does not hold the home admin key.
Aprilia joins that admin network from the LAN. No NSG or guest interface
opens public SSH. The rehearsal operator and host keys are disposable.

## Bootstrap

Run these operations on the controller, not inside a VM. Start with a
dedicated resource group in a region with capacity for all three SKUs.
Check the subscription's actual month-to-date spend and allow for lag,
disks, Private Link, the load balancer, and media egress. Keep the
rehearsal short; `shutdownUtc` (HHMM) schedules daily VM deallocation but
does not remove billed disks or networking.

1. Use `nix develop .#azure-homelab` for the pinned Azure and image tools.
   Build `.#azure-homelab-arm` and deploy that JSON to the rehearsal group
   with `shutdownUtc` set and no `*DiskId` arguments. Verify only
   `juniper-nic` has a public IP, `home-wireguard` is approved, and the
   two VNets have no peering or implicit outbound access.
2. Build `.#azure-seeds`; this builds minimal Gen2 NixOS images, not the
   application closures. Run
   `nix run .#azure-seed-credentials -- <publicIpv4> <new-private-dir>`
   with the template's output. Keep that directory outside the repo and Nix
   store. The bundles contain only the given VM's keys; the operator's
   private key never goes into a VM.
3. Copy each role's VHD to a writable private file, then place that role's
   tar archive on its root partition offline:

   ```console
   guestfish --rw --format=vpc -a <role.vhd> -m /dev/sda2 tar-in <role.tar> /
   ```

   The seed contains WireGuard and SSH material only. Provision application
   credentials separately through SOPS. Never put plaintext secrets in VM
   custom data, ARM parameters, Nix options, or a flake input.
4. Use Azure's [managed disk direct upload] to upload each fixed VHD as a
   Gen2 Linux OS disk. The 4 GiB VHD includes a 512-byte footer, so pass the
   entire file length as `--upload-size-bytes`. After upload, revoke access
   and set the disk's network access policy to `DenyAll` with public network
   access disabled. Resize the unattached disks (the ext4 filesystems grow
   on boot). Deploy the same ARM template with `juniperDiskId` first, then
   with all three disk IDs once Juniper's private health probe is active.
5. Use `wireproxy -c <private-dir>/edge.conf` and
   `wireproxy -c <private-dir>/home.conf` on the controller. These bind
   loopback only and require no root privileges. The generated `ssh_config`
   pins each VM's host key. Aprilia's seed can build the service closures
   before its Gitea runners are enabled. Switch Juniper and Mayzee first,
   then Aprilia after encrypting its repo-scoped runner tokens:

   ```console
   NIX_SSHOPTS="-F <private-dir>/ssh_config" nixos-rebuild switch \
     --flake .#<role> --override-input azure-lab-settings path:<settings-directory> \
     --no-write-lock-file --build-host ssh-ng://aprilia --target-host ssh-ng://<role> \
     --elevate sudo --no-reexec --use-substitutes
   ```

   Build and switch using the committed profiles, not by editing guest files
   or opening a temporary SSH port.

   If the first cross-host switch builds the closure but refuses its
   unsigned local outputs, copy that exact closure before repeating the
   switch. On this disposable lab, the pinned private SSH connection
   authenticates the trusted builder and target for that one transfer:

   ```console
   NIX_SSHOPTS="-F <private-dir>/ssh_config" nix copy \
     --from ssh-ng://aprilia --to ssh-ng://<role> --substitute-on-destination \
     --no-check-sigs <exact-closure-built-by-aprilia>
   ```

   Do not disable the daemon's signature checks or give the Gitea service
   accounts trusted Nix access. Use signed closures for a persistent cache.

The `azure-lab-settings` flake input supplies public overrides and SOPS
ciphertext to the Azure profiles. Copy the default input to a separate
directory and set `dnsSuffix`, `publicIpv4`, and (when DNS points at Juniper)
`publicHttps` in `settings.json`. For deployment pass
`--override-input azure-lab-settings path:<settings-directory> --no-write-lock-file`.
Use a disposable DNS suffix resolving to the reserved address. Keep the
same names during restore drills, since passkeys bind to their HTTPS origin.

For each role, encrypt its credential mapping to the age recipient from
`ssh-to-age < <private-dir>/<role>-host.pub`. Place only the encrypted
`<role>.yaml` in the settings input and list its top-level names in
`settings.json` under `secretFiles.<role>`. The NixOS profiles decrypt with
the matching seed SSH host key. After Gitea provisions the trusted private
repo, obtain its repo-scoped registration token, encrypt it to Aprilia, and
rebuild to start the runners. No one registers a runner in the guest.
After installing `gatus.env` the same way, set `actionsMonitoring` to `true`.
After the runners register, set `actionsRunnerIds` in `settings.json` to
their names and IDs from Gitea's repository-level runner listing. This
enables their online/offline checks without granting Gatus write access.

If bootstrap fails, collect serial output or read-only diagnostics, fix the
repo, then rebuild and redeploy. Don't repair the guest by hand. Keep the
original lab intact while the new topology is being exercised.

[managed disk direct upload]: https://learn.microsoft.com/en-us/azure/virtual-machines/linux/disks-upload-vhd-to-managed-disk-cli
