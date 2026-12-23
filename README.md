# Home Manager

This repository separates standalone Home Manager profiles from system-level
NixOS settings:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `april` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |

`home/` owns user programs, GNOME, and Copilot configuration. `machines/` owns
per-machine overrides. `appearance/` shares the Catppuccin Mocha Pink palette
and fonts (Inter and CaskaydiaCove Nerd Font Mono). The official Catppuccin
modules handle the supported ports; GNOME Shell uses the upstream Catppuccin
GTK theme package. `nixos/lenovo/` owns the login shell and the GDM theme.

Home Manager and the main nixpkgs input are locked together. The legacy input
keeps Vercel and Neofetch available. TeX Live and Slack are desktop-only.
Zotero is left unmanaged while [nixpkgs depends on an end-of-life Firefox ESR
runtime](https://github.com/NixOS/nixpkgs/issues/595059). This does not remove its data.

From the checkout you want to apply, enable Nix flakes if needed, build the
profile, then switch as the matching user (without `sudo`):

```sh
export NIX_CONFIG='extra-experimental-features = nix-command flakes'
nix build --no-link --max-jobs 1 --cores 1 .#homeConfigurations.lenovo.activationPackage
home-manager switch --flake .#lenovo --max-jobs 1 --cores 1
```

Use `desktop` in both commands on the desktop. Before switching an existing
desktop with unmanaged Firefox profiles, set `profiles.default.path` to the
existing profile directory in the machine module, as on the Lenovo. Fully quit
and reopen Firefox to load Firefox Color, uBlock Origin, and Stylus. The
Lenovo's Firefox registry and browsing data are not replaced. Select the
websites you want from the [official Catppuccin userstyles](https://github.com/catppuccin/userstyles)
in Stylus.

Log out and back in to start GNOME Shell with its extensions. Copilot Desktop
has a built-in **Catppuccin Mocha** theme under **Settings → Themes**; Home
Manager does not overwrite the app's private preference database.
Console uses Zsh and a native Mocha terminal palette, independently of the
system login shell. Each switch publishes the profile's desktop entries to the
user applications directory and refreshes its desktop database. The Firefox
launcher always runs the Home Manager browser; the Lenovo system layer also
provides the same add-on policies to the system browser.
On the Lenovo, `~/.config/home-manager` points to the activated source snapshot.
Run `home-manager generations` to find previous generations for rollback.

### Dark Style

Home Manager builds Latte as a native specialisation of the default Mocha
configuration. Each host keeps a single rollback generation containing both
variants. GNOME's **Dark Style** Quick Settings button activates the matching
cached variant without building, using `sudo`, or adding a history entry.
Shell extensions load at login, and programs that only read their settings
on startup need to be reopened after switching themes. Vitals shows CPU,
RAM, both network rates, and root disk usage in the GNOME panel.

## Lenovo NixOS and GDM

From this checkout in a normal host terminal, stage the system generation for
the next boot:

```sh
sudo env 'NIX_CONFIG=extra-experimental-features = nix-command flakes' \
  nixos-rebuild boot --no-flake --max-jobs 1 --cores 1 \
  -I "nixos-config=$PWD/nixos/lenovo/installed.nix" \
  -I nixos-installed-config=/etc/nixos/configuration.nix \
  -I nixpkgs=/nix/var/nix/profiles/per-user/root/channels/nixos
```

The bridge imports the machine's existing `configuration.nix` and preserves its
hardware, filesystems, bootloader, and state version. If the installer config
is elsewhere, use its real path for `nixos-installed-config`. A flake-based
system can import `nixosModules.lenovo` instead. `boot` does not restart the
current desktop; choose the previous generation from the boot menu to roll back.

## Lenovo Wi-Fi

The MediaTek MT7920 uses the NixOS kernel driver `mt7921e`; it is not managed by
Home Manager. If the driver reports `D3cold to D0, device inaccessible` and
NetworkManager has no Wi-Fi device, fully shut down, disconnect external power,
wait 30 seconds, and boot again. Check `lspci -nnk -s 01:00.0` for
`Kernel driver in use: mt7921e` and `nmcli device status` for a Wi-Fi interface.
If the same error returns, troubleshoot it from the NixOS system configuration,
not by changing this flake or disabling Ethernet.
