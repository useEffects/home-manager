{ profile, keep }:

let
  inherit (builtins) filter length readDir;
  directory = dirOf profile;
  matchGeneration = builtins.match "profile-([1-9][0-9]*)-link";
  generation = name: builtins.fromJSON (builtins.head (matchGeneration name));
  newestFirst = builtins.sort (a: b: generation a > generation b) (
    filter (name: matchGeneration name != null) (builtins.attrNames (readDir directory))
  );
  old = builtins.genList (index: builtins.elemAt newestFirst (index + keep)) (
    if length newestFirst > keep then length newestFirst - keep else 0
  );
  isHomeManager = package: package.name == "home-manager-path";
  otherPackages = filter (package: !isHomeManager package);
  current = import (profile + "/manifest.nix");
  redundant =
    name:
    let
      manifest = directory + "/" + name + "/manifest.nix";
    in
    builtins.pathExists manifest
    && (
      let
        packages = import manifest;
      in
      builtins.any isHomeManager packages && otherPackages packages == otherPackages current
    );
in
if builtins.any isHomeManager current then
  builtins.concatStringsSep " " (map (name: toString (generation name)) (filter redundant old))
else
  ""
