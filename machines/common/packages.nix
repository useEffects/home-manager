{ pkgs }:

with pkgs;
[
  vscode
  nixfmt-rfc-style
  discord
  slack
  flameshot
  git
  gh
  go
  git-credential-manager
  nodejs
  nodePackages.vercel
  yarn
  pnpm
  bun
  wrangler
  ngrok
  python3
  gnome-tweaks
  gnomeExtensions.user-themes
  gnomeExtensions.tray-icons-reloaded
  gnomeExtensions.quick-settings-tweaker
  catppuccin-gtk
  texliveFull
  insomnia
  zotero
  slides
  asciinema
  asciinema-agg
]
