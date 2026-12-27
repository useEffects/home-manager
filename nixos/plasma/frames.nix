{ lib }:

let
  patch =
    radius: prefix: fill:
    let
      r = toString radius;
      twice = toString (2 * radius);
      extent = toString (3 * radius);
      rectangle = name: x: y: ''
        <rect id="${prefix}${name}" x="${x}" y="${y}" width="${r}" height="${r}" fill="${fill}"/>
      '';
    in
    ''
      ${rectangle "center" r r}
      ${rectangle "top" r "0"}
      ${rectangle "right" twice r}
      ${rectangle "bottom" r twice}
      ${rectangle "left" "0" r}
      <path id="${prefix}topleft" d="M0 ${r} Q0 0 ${r} 0 V${r} Z" fill="${fill}"/>
      <path id="${prefix}topright" d="M${twice} 0 Q${extent} 0 ${extent} ${r} H${twice} Z" fill="${fill}"/>
      <path id="${prefix}bottomleft" d="M0 ${twice} H${r} V${extent} Q0 ${extent} 0 ${twice} Z" fill="${fill}"/>
      <path id="${prefix}bottomright" d="M${twice} ${twice} H${extent} Q${extent} ${extent} ${twice} ${extent} Z" fill="${fill}"/>
    '';
in
radius: frames: ''
  <svg xmlns="http://www.w3.org/2000/svg" width="${toString (3 * radius)}" height="${toString (3 * radius)}">
    ${lib.concatStrings (lib.mapAttrsToList (patch radius) frames)}
  </svg>
''
