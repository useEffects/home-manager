{ pkgs, legacyPkgs }:

with pkgs;
[
  nixfmt
  discord
  flameshot
  git
  gh
  go
  git-credential-manager
  nodejs
  legacyPkgs.nodePackages.vercel
  yarn
  pnpm
  bun
  wrangler
  ngrok
  python3
  insomnia
  slides
  asciinema
  asciinema-agg
]
