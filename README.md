# NixOS and Home Manager

This repository separates standalone Home Manager profiles from system-level
NixOS settings:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `aprilia` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |

`home/` owns the shared applications, desktop, GNOME metrics, and Copilot
configuration. `nixos/common/` supplies the same GNOME, GDM, and system browser
settings to both hosts. `appearance/` shares Catppuccin and fonts (Inter and
CaskaydiaCove Nerd Font Mono). `users/aprilia/` defines the account name and home.
`hosts/` keeps only machine-specific hardware, boot settings and migration data.

NixOS installs the upstream Catppuccin GTK 3 and GTK 4 stylesheets in the
system theme path and defaults to Mocha without locking the user's theme.
Home Manager applies the full GTK stylesheet per user and adds the official
palette colors for libadwaita widgets. GNOME Shell and Qt use their own
stylesheets and palettes rather than GTK CSS.

Home Manager and the main nixpkgs input are locked together. The legacy input
keeps Vercel and Neofetch available. Neither shared profile installs Slack or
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
not replaced. Select the
websites you want from the [official Catppuccin userstyles](https://github.com/catppuccin/userstyles)
in Stylus.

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

### Dark Style

Home Manager builds Latte as a native specialisation of the default Mocha
configuration. Each host keeps a single rollback generation containing both
variants. GNOME's **Dark Style** Quick Settings button activates the matching
cached variant without building, using `sudo`, or adding a history entry.
Both Shell palettes are available before the selection is applied, including
the panel, Quick Settings, and search results. Some open applications need to
be reopened to load new GTK styles. Vitals shows CPU,
RAM, both network rates, and root disk usage in the GNOME panel.

## Lenovo NixOS and account migration

The installed Lenovo hardware scan and boot settings are in `hosts/lenovo/`.
No files are imported from `/etc/nixos` when building this flake. From the
checkout in a normal host terminal, stage the new system without disturbing the
current login:

```sh
sudo env 'NIX_CONFIG=extra-experimental-features = nix-command flakes' \
  nixos-rebuild boot --flake "$PWD#lenovo" --max-jobs 1 --cores 1
```

This keeps `april` and `/home/april` intact and creates a separate `/home/aprilia`.
Boot into it, sign in as `april`, and set the new user's password with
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

## Lenovo Wi-Fi

The MediaTek MT7920 uses the NixOS kernel driver `mt7921e`; it is not managed by
Home Manager. If the driver reports `D3cold to D0, device inaccessible` and
NetworkManager has no Wi-Fi device, fully shut down (not Restart), unplug the
charger and USB devices, and use [Lenovo's power-drain procedure](https://support.lenovo.com/us/en/solutions/ht509520)
before booting again. Check `lspci -nnk -s 01:00.0` for
`Kernel driver in use: mt7921e` and `nmcli device status` for a Wi-Fi interface.
If the same error returns, troubleshoot it from the NixOS system configuration,
not by changing this flake or disabling Ethernet.
