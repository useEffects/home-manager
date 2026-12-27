{ lib }:

let
  inherit (lib.types) addCheck strMatching;
  octet = "(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])";
  address = "${octet}\\.${octet}\\.${octet}\\.${octet}";
in
{
  ipv4 = strMatching address;
  ipv4Cidr = strMatching "${address}/([0-9]|[12][0-9]|3[0-2])";
  interfaceName = strMatching "[a-zA-Z0-9_.-]{1,15}";
  runtimePath = addCheck (strMatching "/[a-zA-Z0-9_./-]+") (
    path: !lib.hasPrefix "${builtins.storeDir}/" path && !lib.elem ".." (lib.splitString "/" path)
  );
}
