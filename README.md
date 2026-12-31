# NixOS and Home Manager

This repository separates standalone Home Manager profiles from system-level
NixOS settings:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `april` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |
| [`juniper`](hosts/juniper/) | `june` | Homelab edge |
| [`mayzee`](hosts/mayzee/) | `may` | Private home server |
| [`aprilia`](hosts/desktop/) | `aprilia` | Azure stand-in for the desktop worker |
| `homelab` | `may` | Azure VM |
| [`homelab-identity`](hosts/homelab-identity/) | `may` | Separate Azure identity and password vault VM |

`flake.nix` pins inputs and assembles the public outputs.
[`hosts/workstations.nix`](hosts/workstations.nix) composes Home Manager and
NixOS from the workstation entry points. [`hosts/legacy-homelab.nix`](hosts/legacy-homelab.nix)
composes the original VM configurations. The [homelab topology](nixos/homelab-topology/default.nix)
uses one role inventory for the Juniper, Mayzee, and Aprilia modules, Azure
configurations, and seed images.

`home/` owns the shared applications, desktop, GNOME metrics, and Copilot
configuration. `nixos/common/` supplies the shared GNOME and system browser
settings; Lenovo uses SDDM instead of GDM. `appearance/` shares Catppuccin and
fonts (Inter and CaskaydiaCove Nerd Font Mono). Each host defines its account
in its own `hosts/<name>/account.nix`, next to its machine-specific settings.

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

Use `desktop` in both commands on the desktop. On Lenovo, switch
the `lenovo` Home Manager profile as `april`. Before switching an existing
desktop with unmanaged Firefox profiles, set `profiles.default.path` to the
existing profile directory in the host module. Fully quit
and reopen Firefox to load Firefox Color, uBlock Origin, and Stylus from
version-pinned, signed Mozilla Add-ons packages in the Nix store. The managed
browser includes these bundles even on systems whose OS policy overrides the
package policy. The policy grants private-window access only to these managed
add-ons, and Firefox still honors add-ons that opt out of private browsing.
Firefox sets DuckDuckGo as the regular and private search default when the
policy first applies or its search defaults change, including in existing
profiles. Those defaults aren't locked. The Lenovo's original Firefox registry
and browsing data are not replaced. On Lenovo, Firefox uses its native tab
shapes with Catppuccin colors. Tabs and browser popovers have no drop shadows.
Kitty uses rounded Powerline separators with neutral and accent colors.
For new Firefox profiles, Home Manager preloads the
[Catppuccin userstyles catalog](https://userstyles.catppuccin.com/) with both
desktop palettes. Gmail and LeetCode are excluded. Existing profiles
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
provides the same Firefox policies to the system browser.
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
variants without rebuilding, rebooting, or adding a history entry. Only `wheel`
members can start the two fixed system theme services. Activate or boot the
matching NixOS generation before using the switcher.

Lenovo boots Mocha, including the SDDM login screen. Staging Lenovo with
`nixos-rebuild boot` hides generated Latte entries for both the new and retained
generations without changing normal rollback entries. The Latte system remains
available to the desktop at runtime; changing the palette does not restart SDDM
or restyle its already running greeter.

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
palettes and follows GNOME for its native window chrome. In Office Shell,
Copilot takes the active Home Manager palette when it opens. Its web content
uses the app's own theme setting. Reload Kitty's config and restart Copilot
Desktop once after installing the integration. Files, Console, and GNOME
Settings use GTK 4. Other GTK 3 apps may still need a restart after switching
palettes.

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
Volume keys and the Quick Settings slider share Plasma's output-volume service.
The slider follows the default output and cancels a drag if that output changes.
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
swatch row or rendered PNGs in Git. On Plasma, the same ribbons are the
light and dark defaults on displays without a wallpaper override.
The panel extension displays the
[Nepal artwork](wallpapers/nepal-lockscreen.html) on the lock-screen clock
in the active palette and leaves GNOME's password prompt background alone.
The artwork uses symbols from the public-domain
[flag of Nepal](https://commons.wikimedia.org/wiki/File:Flag_of_Nepal.svg).

**Super+Shift+S**, **Print**, the dedicated screenshot hotkey, and
**Super+Print** open GNOME's screenshot tool. Plasma uses Spectacle.

## Lenovo NixOS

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

Lenovo keeps `april` and `/home/april`, including the existing Firefox profile
and registry. The `lenovo-april-migration` package remains an alias for the
standard Lenovo Home Manager activation. The `aprilia` account and runner
workloads belong to the desktop, not the laptop.

## Phone camera for Meet on Lenovo

For a live camera, Lenovo pulls encrypted SRT from the phone and serves a
local browser player. No `sudo`, NixOS rebuild, public IP, DNS, or port
forwarding is needed. The relay itself needs only Wi-Fi, not internet access.
For an already-recorded video, skip the relay: share the phone screen in Meet
and play the video on the phone.

1. As your usual Lenovo user, run `home-manager switch --flake .#lenovo --max-jobs 1 --cores 1`
   from this checkout. Connect both devices to the same trusted Wi-Fi (not a
   guest network that isolates clients). Allow local-network access on the
   phone if prompted, and look up its Wi-Fi IPv4 address.
2. Generate a passphrase locally with `openssl rand -hex 24`. In
   [Larix Broadcaster](https://softvelum.com/larix/) or another SRT camera app
   with Listener support, add a connection with URL `srt://PHONE_IP:8890`
   (use the phone's Wi-Fi IP), **SRT mode: Listener** (Listen), and the
   passphrase in the **SRT passphrase** field. Leave the stream ID empty.
   If shown, set **SRT pbkeylen** to `16` and **Max listener connections** to `1`.
   Select H.264 video and AAC audio. Start streaming with the phone unlocked
   and leave the camera app in the foreground.
3. On Lenovo, create the private environment file before putting the secret
   in it:

   ```sh
   camera_dir="${XDG_CONFIG_HOME:-$HOME/.config}/lenovo-camera"
   install -d -m 700 "$camera_dir"
   touch "$camera_dir/source.env"
   chmod 600 "$camera_dir/source.env"
   ```

   Edit `source.env` in that directory and add this one line, replacing
   `PHONE_IP` and `PASSPHRASE` (the 48 lowercase hex characters from step 2):

   ```ini
   MTX_PATHS_CAMERA_SOURCE=srt://PHONE_IP:8890?passphrase=PASSPHRASE
   ```

   Keep this file out of Git and the Nix store. If the phone's IP changes,
   update the app connection and this file, then restart the user service.
4. Run `systemctl --user start lenovo-camera.service`. On Lenovo, open
   <http://127.0.0.1:8888/camera/> in Chrome or Chromium. In Meet, choose
   **Present now → A tab** and select the player tab. To share camera audio,
   unmute the player and turn on tab audio.

Stop the service with `systemctl --user stop lenovo-camera.service` and stop
the phone stream when done. Nothing starts at login. For errors, use
`journalctl --user -u lenovo-camera.service`. The relay does not record or
transcode; HLS adds a few seconds of delay and Meet still re-encodes the tab.
The player is accessible only on Lenovo, not on a second phone.

Larix documents single-peer SRT Listen for Android and iOS without listing it
as Premium. Its [free streaming limit](https://softvelum.com/larix/premium/)
is 30 minutes without a watermark, then up to 30 more minutes with an overlay.
That is an app limit, not a relay requirement.

## Office Shell on Lenovo

Lenovo signs in through SDDM with catppuccin.nix's theme and opens **Office
Shell (Wayland)** by default. Office Shell uses KDE Plasma with this
repository's desktop extensions and patches. The Home Manager panel and
NixOS session use the same Lenovo KDE packages. The existing `catppuccin-plasma`
session ID and user configuration paths have not changed. Stock Plasma and GNOME stay
selectable in SDDM; the desktop host still uses GNOME and GDM. GNOME can't lock
its own screen without GDM running, so use Office Shell when the laptop needs
to lock.

Home Manager owns the panel, user theme and fonts, Firefox, patched Spectacle,
`lenovo-cooling-status`, the dock migration, and the Baloo and PowerDevil
defaults. Those defaults apply in Office Shell and stock Plasma without
replacing settings saved in System Settings. NixOS keeps boot and login, SDDM
and greeter fonts, palette specialisations, GNOME's AC-lid policy, firmware
services, and the KWin and Qt style plugins.

As `april`, activate the Lenovo Home Manager profile first:

```sh
home-manager switch --flake .#lenovo
```

Then stage the system for the next boot without switching the running session.
A NixOS rebuild is needed to remove the old system copies:

```sh
sudo nixos-rebuild boot --flake .#lenovo
```

The first Plasma login seeds the layout; later builds don't reset it. The Crust
panel shows numbered workspaces, vitals, a centered clock, download speed, and
a spectrum for the default output. Controls sit directly on the bar with a
solid highlight only while hovered; the current workspace number uses the
accent color. The clock opens notifications and the calendar; the status icons
or **Super+Shift+Q** open Quick Settings. Volume, brightness, and status
messages use the same thick slider at the bottom of the screen. Use the volume
chevron to choose the default output.

New Office Shell profiles start with just the top bar. At the next Office
Shell sign-in after the update, Plasma removes the former Office Dock and
its panel if that panel contains only the dock. Panels with other widgets,
their settings, and the desktop wallpaper are left alone.

The Wi-Fi and Bluetooth tiles still toggle their radios; their chevrons open
nearby networks and paired devices. New password-protected networks open KDE's
Wi-Fi settings, and **Pair New Device** opens KDE's Bluetooth wizard.

**Super+Space** opens KRunner in the center of the active screen, a third of the
way down. Type an app, a setting, a calculation, or an indexed filename; use the
arrow keys to select, **Enter** to open, or **Esc** to dismiss. The search field
sits directly on the popup and results use compact icons. Type `?` for search
help. File search uses Baloo's filename-only indexing by default and respects
existing search settings. **Super** opens the app launcher. For a repeated
search, it puts the last result you opened first if it still matches, ignoring
differences in case and spacing. Those choices stay in the local launcher
configuration.

A short swipe up with three or four
fingers, **Super+W**, or the top-left corner shows open windows;
click a preview or its title to switch to it, or use its **×** button (or
middle-click) to close it without leaving Overview. Swipe down to go back, or
sideways to change desktops.
**Super+V** shows clipboard history. Dolphin is "Files" in Plasma; GNOME keeps its own.

**Super+Shift+Print** opens Spectacle's region selector. **Shift+Print** captures
the full screen, and **Super+Print** captures the active window. Spectacle looks
up installed image handlers when you open **Export**, not when the region
selector starts. Your save and clipboard preferences still apply.

On Lenovo, Baloo indexes filenames and basic metadata, not file contents.
KRunner and Dolphin can still find indexed files by name. To opt in to content
indexing, use **System Settings > File Search**. An explicit user setting takes
precedence over the profile default, which does not reset an existing index.

To compare idle RAM across generations, use a fresh Plasma login with the same
power state, indexed folders, and terminal setup. Do not restore browser, chat,
editor, or build workloads. Record any ongoing indexing separately; for the
settled baseline, wait for `balooctl6 status` to report `Idle` with no files
waiting for content indexing. Take five samples one minute apart in each run:

```sh
awk '
  /^MemTotal:/     { total = $2 }
  /^MemAvailable:/ { available = $2 }
  /^SwapTotal:/    { swap = $2 }
  /^SwapFree:/     { swapFree = $2 }
  END {
    printf "RAM used: %.0f MiB (%.1f%%); swap used: %.0f MiB\n",
      (total - available) / 1024, 100 * (total - available) / total,
      (swap - swapFree) / 1024
  }
' /proc/meminfo
```

`MemAvailable` estimates how much RAM new programs can use without swapping,
including reclaimable cache. On the 7.4 GiB Lenovo, 20% used is about 1,517 MiB.
After sampling, check that KRunner still finds a known indexed filename.

The panel's disk percentage matches `df /home`: it excludes unused filesystem
reserves and rounds up, rather than counting reserved blocks as used.

The Plasma Files launcher gives Dolphin's Places sidebar a GNOME Files-style
inset. Hover uses a quiet neutral fill, while selected files keep a muted
accent. The defaults use small icons, compact preview rows, and no floating
selection badges; Ctrl/Shift selection still works. Existing profiles keep
saved `dolphinrc` values, Places, tabs, and per-folder views. Quit Dolphin and
reopen it from Files to pick up the styling and any defaults you haven't
overridden.

The lock screen accepts typing as soon as it appears. If it ever refuses the right
password, press **Ctrl+Alt+F3**, log in, run `sudo loginctl unlock-sessions`, and
press **Ctrl+Alt+F2** to go back.

The first login sets 110% display scale and natural touchpad scrolling. Change
either in System Settings; later builds leave your choice alone.

Lenovo's Home Manager profile installs ONLYOFFICE Desktop Editors. Fully quit and
reopen it after switching between Catppuccin Mocha and Latte. The profile sets the
launcher and editor interface palette and hides the interface theme picker.
Document colors and formatting swatches stay unchanged, and the page-background
toggle still works in Mocha.

Lenovo's Home Manager profile also installs OpenCode Desktop, Claude Desktop,
and ChatGPT Desktop (open Codex inside ChatGPT). The `codex` command is available
separately. Claude uses Anthropic's official Linux beta; Home Manager updates it
without registering an apt repository. Cowork's optional VM setup is not included.

### Desktop architecture

`desktop/nixos.nix` and `desktop/home.nix` are the system and user entry points.
Lenovo's display scaling, lid policy and boot settings remain in `hosts/lenovo/`.
The shared palettes, fonts and window-control tokens remain under `appearance/`.

[`appearance/design.nix`](appearance/design.nix) holds shared sizes: text, spacing,
corners, icons, and tones. The panel, the Plasma theme, Klassy (Qt widgets and
window frames), and Dolphin all read it, so change values there rather than in a
component. Status-bar icon boxes use rounded, opaque fills without borders.
Hover, keyboard focus, and open states are distinguished by fill alone.
Tooltips, notification toasts and on-screen displays use a rounded 1 px neutral
edge. Open controls such as the launcher, clock, Quick Settings and Power
Options use the primary accent on the popup frame, not on the icon box.
Popups and previews are shadow-free. Popups share a 12 px content inset with
Kitty; notification cards inside the list stay borderless. Plasma input fields
use a focus underline rather than a nested box. Spotlight (KRunner) uses its
shell frame, not the application outline.

Overview window and workspace previews have compact corners and an inset that
keeps the previews whole. Inactive previews use the neutral hairline; selection
uses the Catppuccin accent.

KWin draws a one-device-pixel outline directly outside restored app windows and dialogs:
accent when focused and the neutral popup edge when unfocused. It follows
Klassy's frame or samples the app's rendered corners and XWayland shape without
clipping app content. Opaque square or ambiguous client corners are not forced
to round. Klassy rounds the titlebar, but leaves bare client corners square
where there is no decoration to round. Minimized, maximized (including partial
maximize), and fullscreen windows get no outline. Klassy and Lenovo's GTK
window decorations do not draw outer shadows; apps drawing their own shadows
into their content can still show them. Undecorated Wayland clients with
subsurfaces, including native Wayland Firefox, keep their own chrome without
the synthetic outline because the effect cannot sample their composed corners.

| Directory | What it draws |
| --- | --- |
| `desktop/extensions/panel/` | Bar, launcher, Quick Settings, notifications, volume and brightness |
| `desktop/extensions/overview/` | Open windows and desktops (a KWin effect that replaces KDE's Overview) |
| `desktop/extensions/focus-outline/` | App window hairlines (KWin scene items) |
| `desktop/session/` | Lock screen and power menu |
| `desktop/theme/` | Plasma surfaces, color schemes, icons, and Qt and Dolphin style patches |

Office Shell's default Alt+Tab layout uses KDE's Thumbnail Grid with the same
preview frames as Overview. A layout chosen in System Settings takes precedence;
if the Office Shell layout is missing, KWin falls back to the stock grid.

Settings, menus, status controls and file-manager places use Google's Material
Symbols, listed in [`desktop/theme/icons.json`](desktop/theme/icons.json) against
the standard icon names apps request. Unmapped icons fall back to stock themes.
The app tray uses WhiteSur artwork only for explicitly named apps and
otherwise display the app's own icon. Panel and Overview controls share a
16 px glyph box with the traffic-light diameter in Klassy, GTK, Firefox and
Kitty. Klassy centers each dot in a 24 px button instead of sizing it from the
titlebar font. The titlebar uses
the same compact margin above and below the button row. Tray and Overview app
artwork stays unmodified in a 14 px box to balance the inset glyphs; notification
artwork (24 px), launcher thumbnails (40 px), the battery's inset charging bolt
and the power menu's standalone action icons intentionally use their own sizes.

Zorin's [paired shell themes](https://github.com/ZorinOS/zorin-desktop-themes)
informed keeping the same control layout in both palettes. Office Shell uses
Plasma APIs and its own opaque Catppuccin surfaces.

`desktop/theme/klassy-flat.patch` flattens Klassy's controls.
`desktop/theme/klassy-popups.patch` styles its Qt 6 widget menus, dropdowns and
tooltips separately from window decorations. GTK 3 and 4 use the same inset and
palette for menus, popovers and tooltips. Qt 5 uses Breeze with the same palette
and no drop shadows. GTK 2 and applications that draw their own popups keep
their own geometry.

Native app tabs keep their original fills and contents without drop shadows.
In Mocha and Latte, inactive tabs use the same Surface 0 hairline as Quick
Settings; selected tabs use a hairline in the palette accent. The styles
cover GTK 2 `GtkNotebook` (X11/XWayland, via its pixmap engine), GTK 3 and GTK 4
`GtkNotebook`, GTK 4 libadwaita `AdwTabBar`, Qt 6 Klassy, and Qt 5 Breeze.
The Klassy and Breeze patches affect Qt widget tabs and Qt Quick styles that
delegate their tabs to `QStyle`, such as `org.kde.desktop`. Qt takes the
outline colors from the application palette even when a tab supplies its
own fill colors. The standalone Qt Quick Breeze style (`org.kde.breeze`)
and Plasma's SVG tab art are separate and unchanged. Browser and Electron
tabs, other custom tabs and apps that don't load the host style and palette
do not inherit these changes. System Settings can override the default Qt
widget style.

On the lock screen, only `LockExtras.qml` may import KDE's private modules. If
`LockScreen.qml` fails to load, KDE shows an emergency screen that can't unlock
(seen in Plasma 6.8.4). KWin reads the lock screen and Overview at login, so changes
to either need a new login.

Run `plasma-catppuccin mocha` or `plasma-catppuccin latte`, or use Dark Style in
Quick Settings, to switch NixOS and Home Manager together without resetting the
layout. The switcher uses the same fixed system services as GNOME. If the
system switch fails, Home Manager is left alone; if Home Manager fails, the
switcher restores the previous system palette. On Plasma login, the system
palette follows the saved Home Manager palette without changing the layout or
writing boot entries. Plain GTK 4 apps use the active palette by default unless
they set their own appearance. Apps that cache their palette may need restarting.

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
`ssh -i ~/.ssh/homelab may@homelab.tailnet.internal`. Tailscale is not enabled
by the Lenovo or desktop profiles. Pi-hole handles the legacy network's DNS;
disconnect the client to restore normal DNS if the VM is offline.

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
