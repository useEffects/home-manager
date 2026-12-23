# Home Manager

This flake manages two standalone Home Manager profiles:

| Profile | User | Machine |
|---|---|---|
| `lenovo` | `april` | Lenovo laptop |
| `desktop` | `aprilia` | Desktop |

`flake.nix` maps each profile to its user and machine module. Keep shared programs
and packages in `machines/common`, GNOME settings in `machines/common/gnome`,
and machine-specific choices in `machines/lenovo` or `machines/desktop`.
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

Use `desktop` in both commands on the desktop. Log out and back in after first
installing the GNOME Shell extensions, and restart Firefox to load its policies.
Firefox keeps its existing profile and uses Catppuccin Mocha Pink by default.
On the Lenovo, `~/.config/home-manager` points to the activated source snapshot.
Run `home-manager generations` to find previous generations for rollback.

## Lenovo Wi-Fi

The MediaTek MT7920 uses the NixOS kernel driver `mt7921e`; it is not managed by
Home Manager. If the driver reports `D3cold to D0, device inaccessible` and
NetworkManager has no Wi-Fi device, fully shut down, disconnect external power,
wait 30 seconds, and boot again. Check `lspci -nnk -s 01:00.0` for
`Kernel driver in use: mt7921e` and `nmcli device status` for a Wi-Fi interface.
If the same error returns, troubleshoot it from the NixOS system configuration,
not by changing this flake or disabling Ethernet.
