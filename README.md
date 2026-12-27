# NixOS and Home Manager

This repository separates standalone Home Manager profiles from system-level
NixOS settings:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `aprilia` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |

`home/` owns the shared applications, desktop, GNOME metrics, and Copilot
configuration. `nixos/common/` supplies the same GNOME, GDM, and system browser
settings to both hosts; Lenovo then replaces GDM with SDDM. `appearance/` shares Catppuccin and fonts (Inter and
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
not replaced. For new Firefox profiles, Home Manager preloads the
[Catppuccin userstyles catalog](https://userstyles.catppuccin.com/) with
both desktop palettes. Gmail and LeetCode are excluded. Existing profiles
can install or refresh the bundle through
**Stylus → Manage → Import** using
`${XDG_DATA_HOME:-$HOME/.local/share}/catppuccin/stylus-import.json`. The bundle
does not include Stylus preferences, but importing it can update installed
Catppuccin styles with matching names. Reimporting alone does not remove
previously installed styles; delete unwanted copies in **Stylus → Manage**.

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
come from the pinned package. Kitty uses GNOME's appearance for both its
terminal palette and Wayland frame. Copilot Desktop's launcher loads both GTK 3
palettes and follows GNOME for its native window chrome; its web content uses
the app's own theme setting. Reload Kitty's config and restart Copilot Desktop
once after installing the integration. Files, Console, and GNOME Settings use
GTK 4. Other GTK 3 apps may still need a restart after switching palettes.

`neofetch` opens the shared Fastfetch summary with an aligned layout and a
blue, pink, and light Catppuccin NixOS snowflake. Ranger uses the active
Catppuccin theme and previews images, PDF covers and video frames inline in
Kitty. Other terminals get character-based image previews. Archives, audio
metadata, text and supported office documents have text previews. `htop` is
installed and uses the terminal's Catppuccin colors with a preset for each palette.
`vi` and `vim` open Vim; `nvim` opens AstroNvim in the active Catppuccin palette.
One [Vim bindings file](home/dots/vim/bindings.nix) configures all three editors,
including VS Code via VSCodeVim. AstroNvim comes with syntax highlighting and
language servers for Python, JavaScript/TypeScript, and Bash; Nix supplies its
plugins and tooling without first-launch downloads.
In Copilot CLI, press **Alt+V** to attach an image from the clipboard;
Kitty's **Ctrl+Shift+V** remains text paste.
On GNOME Wayland, new Kitty windows request 75% of the
primary display's logical width and height; other compositors use the
configured fallback size. Zsh sources a prebuilt Starship initialization
script and skips NixOS's fallback prompt and duplicate completion setup.
The usual completion security audit still runs on first use.

On Lenovo, launch **Albion Online** from the app grid. Home Manager supplies
the native Linux launcher; the game files and updates live in `~/albiononline`
and download through the launcher on first use.

The full-width panel uses edge-to-edge Catppuccin hover and focus colors.
It shows CPU, RAM, and root disk usage on the left, a 12-hour
clock in the center, and download speed for NetworkManager's primary
connection alongside teal network and mauve sound icons on the right.
The battery icon is red at 20% or less, yellow through 50%, and green above
50% in both the panel and Quick Settings.
Vitals readings have a six-pixel gap. On Lenovo, the CPU package temperature
is green below 65°C, yellow from 65°C, and red from 80°C. Quick Settings
gives controls their own Catppuccin accents and uses contrasting knobs on
the audio and brightness sliders. The clock menu lists notifications as
separate cards, including multiple notifications from the same app.
The top bar groups app tray icons in one full-height hover area with the same
padding and spacing as Quick Settings. Each app keeps its own menu.
The equalizer gives each of its seven frequency bands a Catppuccin color and
highlights beats from the default audio output while a media player is playing.
It uses no microphone or saved audio, settles to dots in silence or when muted,
and is hidden on the lock screen.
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

**Super+Shift+S**, **Print**, the dedicated screenshot hotkey, and
**Super+Print** open GNOME's screenshot tool. Plasma uses Spectacle.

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

Closing Lenovo's lid on AC power turns off the built-in display and keeps
GNOME and background processes running without automatically locking or
sleeping. External monitors stay usable. Opening the lid or unplugging
restores normal power and idle rules. Manual locking and sleep still work.
Keep the running laptop ventilated; don't put it in a bag with the lid shut.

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

## Lenovo Plasma

Lenovo signs in through SDDM with catppuccin.nix's theme and opens **Catppuccin
Plasma (Wayland)** by default. GNOME stays selectable in SDDM's session menu; the
desktop host still uses GNOME and GDM. GNOME can't lock its own screen without
GDM running, so use Plasma when the laptop needs to lock.

NixOS supplies KDE, SDDM, and the widget style, while Home Manager supplies the
panel, icons, fonts, and palette. Activate the Lenovo Home Manager profile first.
On the migration account (`april`), run:

```sh
nix build --out-link "$HOME/.local/state/home-manager/lenovo-april-migration" \
  .#lenovo-april-migration
"$HOME/.local/state/home-manager/lenovo-april-migration/activate"
```

For `aprilia`, use `home-manager switch --flake .#lenovo` instead. Then stage
the system for the next boot without switching the running session:

```sh
sudo nixos-rebuild boot --flake .#lenovo
```

The first Plasma login seeds the layout; later builds don't reset it. The Crust
panel has workspace pills, vitals, a centered clock, download speed, and a
spectrum for the default output. The clock opens notifications and the calendar;
the status icons or **Super+Shift+Q** open Quick Settings. Volume, brightness,
and status messages use the same thick slider at the bottom of the screen.

**Super** opens the app launcher; type to search apps and settings. A short swipe up
with three or four fingers, **Super+W**, or the top-left corner shows open windows;
swipe down to go back, and middle-click a window to close it. Swiping sideways
changes desktop. **Super+V** shows clipboard history. Dolphin is "Files" in Plasma;
GNOME keeps its own.

The lock screen accepts typing as soon as it appears. If it ever refuses the right
password, press **Ctrl+Alt+F3**, log in, run `sudo loginctl unlock-sessions`, and
press **Ctrl+Alt+F2** to go back.

The first login sets 110% display scale and natural touchpad scrolling. Change
either in System Settings; later builds leave your choice alone.

### Design

[`appearance/design.nix`](appearance/design.nix) holds every size: text, spacing,
corners, icons, and tones. The panel, the Plasma theme, Klassy (Qt widgets and
window frames), and Dolphin all read it, so change values there rather than in a
component. Surfaces are flat, with no borders, shadows, blur, or translucency.

| Directory | What it draws |
| --- | --- |
| `nixos/plasma/panel/` | Bar, launcher, Quick Settings, notifications, volume and brightness |
| `nixos/plasma/overview/` | Open windows and desktops (a KWin effect that replaces KDE's Overview) |
| `nixos/plasma/session/` | Lock screen and power menu |

Status and action glyphs are Google's Material Symbols, listed once in
[`nixos/plasma/icons.json`](nixos/plasma/icons.json) against the standard icon
names that apps ask for. Everything else comes from WhiteSur, with folders tinted
in the accent. Tray apps keep their own artwork and menus.

`nixos/plasma/klassy-flat.patch` removes Klassy's outlines and shadows. If a
Klassy update rejects it, the system build fails before anything is activated.

On the lock screen, only `LockExtras.qml` may import KDE's private modules. If
`LockScreen.qml` fails to load, KDE shows an emergency screen that can't unlock
(seen in Plasma 6.8.4). KWin reads the lock screen and Overview at login, so changes
to either need a new login.

Run `plasma-catppuccin mocha` or `plasma-catppuccin latte`, or use Dark Style in
Quick Settings, to change palettes without resetting the layout. Apps that cache
their palette may need restarting.

Plasma's AC profile turns off the display on lid close without suspending;
this policy still needs a check on the physical laptop before relying on it
for unattended work.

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

## Lenovo Wi-Fi

The MediaTek MT7920 uses the NixOS kernel driver `mt7921e`, the only Linux
driver for this card; it is not managed by Home Manager. The card can get stuck
powered off (`D3cold to D0, device inaccessible`), so `hosts/lenovo/wifi.nix`
disables the driver's ASPM, keeps the card and its root port out of D3cold, and
runs `lenovo-wifi-recover.service` at boot and after resume. That service resets
the PCIe slot and rescans when `mt7921e` is not bound; check it with
`journalctl -u lenovo-wifi-recover`, or rerun it with
`sudo systemctl start lenovo-wifi-recover`.

If NetworkManager still has no Wi-Fi device, fully shut down (not Restart),
unplug the charger and USB devices, and use [Lenovo's power-drain procedure](https://support.lenovo.com/us/en/solutions/ht509520)
before booting again. Check `lspci -nnk -s 01:00.0` for
`Kernel driver in use: mt7921e` and `nmcli device status` for a Wi-Fi interface.
If the same error keeps returning, try `pcie_port_pm=off` in Lenovo's
`boot.kernelParams` (costs some battery) rather than disabling Ethernet.
