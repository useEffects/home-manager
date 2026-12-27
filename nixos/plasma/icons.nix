{ lib, pkgs }:

{
  name,
  color,
  shadow,
  foreground,
  dark,
}:

let
  glyphs = {
    folder = "";
    user-home = ''<path d="m12 18 4-3 4 3v5h-3v-3h-2v3h-3z"/>'';
    user-desktop = ''<path d="M11 15h10v6h-4v2h2v1h-6v-1h2v-2h-4zm1.5 1.5v3h7v-3z" fill-rule="evenodd"/>'';
    folder-documents = ''<path d="M13 14h5l2 2v8h-7zm2 3v1h3v-1zm0 3v1h3v-1z" fill-rule="evenodd"/>'';
    folder-download = ''<path d="M15 14h2v5l2-2 1.5 1.5-4.5 4.5-4.5-4.5L13 17l2 2z"/>'';
  };
  icon = badge: ''
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
      <path fill="${shadow}" d="M3 9a2 2 0 0 1 2-2h7a3 3 0 0 1 2 1l2 2h11a2 2 0 0 1 2 2v11H3z"/>
      <path fill="${color}" d="M3 13a2 2 0 0 1 2-2h22a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>
      <path fill="#ffffff" opacity=".24" d="M3 13a2 2 0 0 1 2-2h22a2 2 0 0 1 2 2v.5H3z"/>
      <g fill="${foreground}" opacity=".75">${badge}</g>
    </svg>
  '';
  index = pkgs.writeText "${name}-index.theme" ''
    [Icon Theme]
    Name=${name}
    Inherits=${if dark then "WhiteSur-dark,breeze-dark" else "WhiteSur-light,breeze"},Adwaita,hicolor
    Directories=scalable/places,symbolic/status

    [scalable/places]
    Size=32
    MinSize=12
    MaxSize=512
    Context=Places
    Type=Scalable

    [symbolic/status]
    Size=16
    MinSize=12
    MaxSize=32
    Context=Status
    Type=Scalable
  '';
  vitals = pkgs.gnomeExtensions.vitals;
in
''
  icons="$out/share/icons/${name}"
  install -Dm644 ${index} "$icons/index.theme"
  mkdir -p "$icons/symbolic"
  ln -s ${vitals}/share/gnome-shell/extensions/${vitals.extensionUuid}/icons/gnome "$icons/symbolic/status"
  ${lib.concatStrings (
    lib.mapAttrsToList (id: badge: ''
      install -Dm644 ${pkgs.writeText "${id}.svg" (icon badge)} "$icons/scalable/places/${id}.svg"
    '') glyphs
  )}
  ln -s folder.svg "$icons/scalable/places/inode-directory.svg"
''
