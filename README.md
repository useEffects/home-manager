# NixOS and Home Manager

This repository separates standalone Home Manager profiles from system-level
NixOS settings:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `aprilia` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |
| `homelab` | `may` | Azure VM |
| [`homelab-identity`](hosts/homelab-identity/) | `may` | Separate Azure identity and password vault VM |

`home/` owns the shared applications, desktop, GNOME metrics, and Copilot
configuration. `nixos/common/` supplies the same GNOME, GDM, and system browser
settings to both hosts. `appearance/` shares Catppuccin and fonts (Inter and
CaskaydiaCove Nerd Font Mono). `users/aprilia/` defines the account name and home.
`hosts/` keeps only machine-specific hardware, boot settings and migration data.

NixOS installs the upstream Catppuccin GTK 3 and GTK 4 stylesheets in the
system theme path and defaults to Mocha without locking the user's theme.
The GTK 2 fallback uses a native Catppuccin `gtkrc`. Home Manager applies the
upstream GTK 3 and GTK 4 styles per user with flat window surfaces, and
libadwaita uses the same palette. Qt 5 and Qt 6 use the official Catppuccin
palettes with Fusion, including Qt-based KDE apps that follow the Qt settings.
Apps that draw their own UI still need an app-specific theme.

Home Manager and the main nixpkgs input are locked together. The legacy input
keeps Vercel available. Neither shared profile installs Slack or
TeX Live. The system input pins the Lenovo's current NixOS revision separately.
Zotero is left unmanaged while [nixpkgs depends on an end-of-life Firefox ESR
runtime](https://github.com/NixOS/nixpkgs/issues/595059). This does not remove its data.

From the checkout you want to apply, enable Nix flakes if needed, build the
profile, then switch as the matching user (without `sudo`):

```sh
export NIX_CONFIG='extra-experimental-features = nix-command flakes'
nix build --no-link --max-jobs 1 --cores 1 .#homeConfigurations.lenovo.activationPackage
home-manager switch --flake .#lenovo --max-jobs 1 --cores 1
```

Use `desktop` in both commands on the desktop. On Lenovo, don't run the
`lenovo` Home Manager profile while signed in as `april`; see the migration
below. Before switching an existing
desktop with unmanaged Firefox profiles, set `profiles.default.path` to the
existing profile directory in the host module. Fully quit
and reopen Firefox to load Firefox Color, uBlock Origin, and Stylus from
version-pinned, signed Mozilla Add-ons packages in the Nix store. The managed
browser includes these bundles even on systems whose OS policy overrides the
package policy. The Lenovo's original Firefox registry and browsing data are
not replaced. Home Manager preloads the [official Catppuccin userstyles
catalog](https://userstyles.catppuccin.com/) into Stylus for new Firefox profiles
with the configured accent and both desktop palettes. Existing profiles can load
the whole catalog once through **Stylus → Manage → Import** using
`${XDG_DATA_HOME:-$HOME/.local/share}/catppuccin/stylus-import.json`. The bundle
does not include Stylus preferences, but importing it can update installed
Catppuccin styles with matching names. Only sites with official ports are
covered; manage or disable individual styles in Stylus.

Log out and back in for newly installed GNOME Shell extensions. Home Manager
keeps Copilot CLI settings writable, silences its beeps, and lets it use the
terminal palette. `COPILOT_TELEMETRY_DISABLED` opts out of Copilot-owned CLI
telemetry; it does not disable server-side telemetry or separately configured
OpenTelemetry. Copilot Desktop's own theme and sounds remain in its app settings.
Stock Discord doesn't load the official custom CSS port.
Console uses Zsh and a native Catppuccin terminal palette, independently of the
system login shell. Each switch publishes the profile's desktop entries to the
user applications directory and refreshes its desktop database. The Firefox
launcher always runs the Home Manager browser; the Lenovo system layer also
provides the same add-on policies to the system browser.
`~/.config/home-manager` points to the activated source snapshot.
Run `home-manager generations` to find previous generations for rollback.
Home Manager and NixOS keep the latest four generations when switching forward.
Home Manager also prunes redundant legacy package snapshots older than the
latest four, preserving snapshots with different independently installed
packages. The systemd-boot menu also keeps four generations. Weekly Nix
garbage collection frees unreferenced store paths. To run it immediately after
activating the NixOS configuration, use
`sudo systemctl start nix-gc.service`.

### Dark Style

Home Manager and NixOS build Latte as a native specialisation of the default
Mocha configuration. GNOME's **Dark Style** button activates both prebuilt
variants without rebuilding, rebooting, or adding a history entry. NixOS keeps
Mocha as the boot default. On the shared NixOS configuration, only `wheel`
members can start either of the two fixed system theme services. Install the
NixOS generation with `nixos-rebuild switch` once before using the system toggle.
Both Shell palettes are available before the selection is applied. The Shell
theme adapts Catppuccin's split menu buttons to the GNOME 51 layout. GTK 4.20
and later keep both palettes in the same stylesheet, so open windows can follow
GNOME's color preference after loading it. The app grid, dash, and search use
the same flat palette. The dash pins only VS Code, Kitty, Firefox, Copilot Desktop,
and Files; other apps remain searchable. Searching for “terminal” finds Kitty;
Console is still available by name. Native GTK window chrome, Kitty’s Wayland
titlebar, and the GNOME panel use the active Catppuccin Crust color. GTK,
Firefox, and Kitty's Wayland titlebar use the same compact group: 16 px circles
with 8 px gaps and no glyphs, ordered minimize (yellow), maximize (green), and
close (red) on the right. Window titles use the active palette's foreground. VS Code uses native
decorations. Only Kitty's Wayland renderer is rebuilt; its other binaries
come from the pinned package. Restart open Kitty and GTK 3 apps after
installing the new window styles. Copilot Desktop's launcher supplies the same
GTK 3 frame CSS to its bundled toolkit; web content uses the app's own theme
setting. Files, Console, and GNOME Settings use GTK 4. Firefox and the Copilot
AppImage ship GTK 3 integrations, which cannot be replaced by a theme setting.

`neofetch` opens the shared Fastfetch summary with an aligned layout and a
blue, pink, and light Catppuccin NixOS snowflake. Ranger uses the active
Catppuccin theme and previews images, PDF covers and video frames inline in
Kitty. Other terminals get character-based image previews. Archives, audio
metadata, text and supported office documents have text previews.
In Copilot CLI, press **Alt+V** to attach an image from the clipboard;
Kitty's **Ctrl+Shift+V** remains text paste.
On GNOME Wayland, new Kitty windows request 75% of the
primary display's logical width and height; other compositors use the
configured fallback size. Zsh sources a prebuilt Starship initialization
script and skips NixOS's fallback prompt and duplicate completion setup.
The usual completion security audit still runs on first use.

The full-width panel uses edge-to-edge Catppuccin hover and focus colors.
It shows CPU, RAM, and root disk usage on the left, a 12-hour
clock in the center, and download speed for NetworkManager's primary
connection alongside teal network and mauve sound icons on the right.
The battery icon is red at 20% or less, yellow through 50%, and green above
50% in both the panel and Quick Settings.
Vitals readings have a six-pixel gap. On Lenovo, the CPU package temperature
is green below 65°C, yellow from 65°C, and red from 80°C. Quick Settings
gives controls their own Catppuccin accents and uses contrasting knobs on
the audio and brightness sliders. The top bar's mauve equalizer shows five
frequency bands from the default audio output while a media player is
playing. It uses no microphone or saved audio, settles to dots in silence
or when muted, and is hidden on the lock screen.
Overview and the lock screen keep the panel palette. Sign out and back in
once if the panel extension was installed or updated after GNOME started.
**Alt+Tab** switches individual windows across workspaces; **Super+Tab**
still groups windows by app.

### Wallpapers and screenshots

GNOME selects separate Latte and Mocha ribbon wallpapers for light and dark
mode. Home Manager builds both at 4K from [the ribbon artwork](wallpapers/wavy.html)
using Catppuccin gradient stops on the original ribbon composition, without a
swatch row or rendered PNGs in Git. The panel extension displays the
[Nepal artwork](wallpapers/nepal-lockscreen.html) on the lock-screen clock
in the active palette and leaves GNOME's password prompt background alone.
The artwork uses symbols from the public-domain
[flag of Nepal](https://commons.wikimedia.org/wiki/File:Flag_of_Nepal.svg).

**Super+Shift+S** opens Flameshot with the active Catppuccin palette.
GNOME Wayland may ask for permission to share the screen; the shortcut uses
the normal screenshot portal. **Print** still opens GNOME's screenshot tool.

## Lenovo NixOS and account migration

The installed Lenovo hardware scan and boot settings are in `hosts/lenovo/`.
No files are imported from `/etc/nixos` when building this flake. From a normal
host terminal in the checkout, build and activate the configuration immediately:

```sh
sudo env 'NIX_CONFIG=extra-experimental-features = nix-command flakes' \
  nixos-rebuild switch --flake "$PWD#lenovo" --max-jobs 1 --cores 1
```

Lenovo prefers up to 4 GiB of zram (priority 100), with a 32 GiB
`/var/swapfile` fallback (priority 10). The new boot configuration disables
zswap to avoid double compression. Allow 32 GiB of disk space before
activating this generation. Use `swapon --show` to check the devices and
priorities. Rolling back does not remove the disk swapfile.

On the IdeaPad Slim 3 15IWC11 (83RR), NixOS applies Lenovo's Efficient Thermal
Dissipation preset (mode 4) at boot. Lenovo firmware still controls fan speed.
Run `lenovo-cooling-status` without `sudo` to read the selected preset and CPU
package temperature. It cannot verify fan rotation because Linux has no
working RPM reading. `sudo systemctl stop lenovo-cooling.service` restores the
prior preset until the service is started again or the machine reboots.

This keeps `april` and `/home/april` intact and creates a separate `/home/aprilia`.
While signed in as `april`, set the new user's password with
`sudo passwd aprilia`. Sign in as `aprilia` and verify the login before changing
the fallback account. No existing home directory is moved or copied.

The original checkout may be private to `april`. To apply Home Manager from
the new login, first build and retain the new user's activation package from
the checkout as `april`:

```sh
nix build --max-jobs 1 --cores 1 --print-out-paths \
  --out-link "$HOME/.local/state/home-manager/aprilia-migration" \
  .#homeConfigurations.lenovo.activationPackage
```

In the `aprilia` login, run `/nix/store/…-home-manager-generation/activate`
using the store path printed above. During migration, the
`lenovo-april-migration` package is a temporary Home Manager activation for
the original account and preserves its Firefox profile. Neither activation
changes the login credentials.

## Desktop NixOS

The desktop Home Manager profile and shared `nixosModules.desktop` are ready.
Before building the desktop system, capture **that machine's** hardware scan
in `hosts/desktop/hardware-configuration.nix` and its boot and state settings
in `hosts/desktop/system.nix` (which must import the scan). On the desktop:

```sh
sudo nixos-generate-config --show-hardware-config > hosts/desktop/hardware-configuration.nix
```

Once both files are tracked, the flake exposes `nixosConfigurations.desktop`.
Don't reuse Lenovo's disk UUIDs or commit secrets from the desktop installer.

## Azure homelab

For the three-host WireGuard topology, see the [Juniper, Mayzee, and Aprilia
rehearsal](nixos/homelab-topology/README.md). The single-host Headscale setup
below is the legacy lab.

The `homelab` NixOS configuration runs on an Azure VM with four vCPUs, 8 GiB
of RAM and an ext4 disk. The admin is `may`. The web apps are public over
HTTPS and use their own login settings. SSH and Pi-hole DNS are accessible
only from the Headscale network.

| App | HTTPS address |
|---|---|
| Immich | <https://homelab-may.trafficmanager.net:2283> |
| Gitea | <https://homelab-may.trafficmanager.net:3000> |
| Uptime Kuma | [Public status](https://homelab-may.trafficmanager.net:3001/status/homelab) · [Admin dashboard](https://homelab-may.trafficmanager.net:3001/dashboard) |
| Navidrome | <https://homelab-may.trafficmanager.net:4533> |
| Pi-hole | <https://homelab-may.trafficmanager.net:8081/admin/> |
| Vaultwarden | <https://homelab-may.trafficmanager.net:8222> |
| Jellyfin | <https://homelab-may.trafficmanager.net:8920> |

On a device with the Tailscale client, enroll with a single-use key and
`sudo tailscale up --login-server=https://homelab-may.centralindia.cloudapp.azure.com --auth-key=<key>`.
On Android, select **Use an alternate server** and enter the same URL.
Headscale accepts `headscale preauthkeys create --user 1` on the VM; for the
first device, run it via Azure VM Run Command. After joining, connect with
`ssh -i ~/.ssh/homelab may@homelab.tailnet.internal`. The Lenovo and desktop
configurations install the client but do not enroll automatically. Pi-hole
handles the network's DNS; disconnect the client to restore normal DNS if
the VM is offline.

### Passkeys

[Pocket ID](https://github.com/pocket-id/pocket-id) is open source and runs on
the VM without a hosted identity provider. First-admin setup is reachable only
from the Headscale network:
<https://homelab-may-id.trafficmanager.net:8443/setup>. On your enrolled device,
create the `may` account using the same email as your existing app accounts.
Register a passkey and a backup passkey. The existing app logins remain in
place until the accounts are linked and sign-in is verified.
Keep a backup of the sops age key and the Pocket ID database so that you can
recover your passkey sign-in if the VM is lost.

### App credentials

Read an initial login with
`sops decrypt --extract '["logins"]["immich"]' hosts/homelab/secrets.yaml`.
Keep a safe backup of the age key. The admin account and Pi-hole and
Vaultwarden admin secrets are managed by sops-nix; the other apps manage
their own accounts after first setup. Immich and Vaultwarden use email
addresses, and Vaultwarden users choose their own master passwords. Put
movies, shows and music under `/srv/media/{movies,shows,music}`.

Immich, Gitea, Vaultwarden and Headscale use local PostgreSQL. Jellyfin,
Navidrome, Pi-hole and Uptime Kuma use their built-in SQLite databases.
Official Catppuccin themes are enabled for Gitea, Navidrome and Jellyfin. For
Jellyfin v12, select a Legacy or TV layout in each browser to see the theme.
There is no off-VM backup of app data by default.

### Live camera and rewind

Open <https://homelab-may.trafficmanager.net:8446> on the phone and enter the
publisher password. Read it with
`sops decrypt --extract '["logins"]["rewind-publisher"]' hosts/homelab/secrets.yaml`.
Allow camera access, start the stream, and share the generated watch link.
Viewers can pause, skip back 5 or 10 seconds, scrub the shared history from
before they joined, or select **Go Live**. The VM caches at least an hour of
history once the window fills. Viewers need neither Tailscale nor a camera.
Anyone with the link can watch while the stream is live; there is no replay
after it stops.

Publishing requires a browser with H.264 and a network that can reach the VM
on UDP port 8189. The phone targets 1080p at up to 8 Mb/s when the camera and
connection can keep up. Browser encoding is lossy, but the VM does not
re-encode the video. Azure bills outbound traffic per viewer; high-bitrate
streams use more data.

### Azure deployment

Render the ARM template from `nixosConfigurations.homelab.config.system.build.azureTemplate`.
For a fresh host, deploy with `deployVm=false` first to reserve the public
address and DNS names. Record the `publicIpv4` output in
`hosts/homelab/address.nix` so enrolled devices can reach the relay.

Build and install NixOS **on Azure**, onto an empty 128 GiB Gen2 OS disk
attached to an installer VM. Point disko's `disko.devices.disk.os.device` at
the verified staging disk, never the installer's own boot disk. The regular
configuration uses the GPT labels at boot. Generate the final Ed25519 host
key on the installer, add its public age recipient to `.sops.yaml`, run
`sops updatekeys hosts/homelab/secrets.yaml`, and place the key in the new
disk's `/etc/ssh` before installation. Detach the installed disk and deploy
with `osDiskId` set to its resource ID. None of these deployments opens SSH.

Leave `publicApps=false` during onboarding. Create and verify the application
admins over Headscale before redeploying the same disk with `publicApps=true`.
Keep `osDiskId` set on later ARM redeployments. Build routine NixOS updates
on the VM with `sudo nixos-rebuild switch --flake /path/to/checkout#homelab`.

### Identity and vault recovery

Keep Pocket ID and Vaultwarden on a separate VM with its own PostgreSQL
instance, disk, and HTTPS names. Prefer a different Azure region when the
subscription allows it. Use Headscale for management and backup traffic, not
as a dependency for serving production sign-ins. Do not expose Pocket ID's
first-admin setup to the public internet.

Send encrypted, versioned PostgreSQL backups and Vaultwarden's files to the
homelab using the [backup and restore runbook](nixos/homelab-recovery/README.md).
Restore into separate databases to verify a backup; do not replicate over
the running applications' databases. A second VM in the same subscription
does not protect against a subscription-wide outage or deletion. Keep an
encrypted copy outside the subscription, along with the keys and instructions
needed to recover without first logging into Pocket ID or Vaultwarden.

For a drill, use synthetic data and a dedicated Azure resource group. Check
month-to-date spend and projected charges before provisioning. Delete the
drill group when finished: deallocating a VM alone does not stop disk and public
IP charges. Do not move production DNS or delete the live homelab during a
drill.

## Lenovo Wi-Fi

The MediaTek MT7920 uses the NixOS kernel driver `mt7921e`; it is not managed by
Home Manager. If the driver reports `D3cold to D0, device inaccessible` and
NetworkManager has no Wi-Fi device, fully shut down (not Restart), unplug the
charger and USB devices, and use [Lenovo's power-drain procedure](https://support.lenovo.com/us/en/solutions/ht509520)
before booting again. Check `lspci -nnk -s 01:00.0` for
`Kernel driver in use: mt7921e` and `nmcli device status` for a Wi-Fi interface.
If the same error returns, troubleshoot it from the NixOS system configuration,
not by changing this flake or disabling Ethernet.
