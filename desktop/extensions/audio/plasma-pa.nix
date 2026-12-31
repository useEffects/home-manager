{ plasma-pa }:

plasma-pa.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./plasma-pa-output-volume.patch ];
})
