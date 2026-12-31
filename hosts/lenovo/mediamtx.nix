{
  config,
  lib,
  pkgs,
  ...
}:

let
  sourceFile = "${config.xdg.configHome}/lenovo-camera/source.env";
  hlsAddress = "127.0.0.1:8888";
  mediaConfig = pkgs.writeText "lenovo-camera.json" (
    builtins.toJSON {
      hls = true;
      inherit hlsAddress;
      hlsAllowOrigins = [ "http://${hlsAddress}" ];
      hlsVariant = "fmp4";
      hlsAlwaysRemux = true;
      hlsSegmentMaxSize = "4M";
      srt = false;
      rtsp = false;
      rtmp = false;
      webrtc = false;
      moq = false;
      api = false;
      metrics = false;
      pprof = false;
      playback = false;

      authInternalUsers = [
        {
          user = "any";
          ips = [ "127.0.0.1" ];
          permissions = [
            {
              action = "read";
              path = "camera";
            }
          ];
        }
      ];
      pathDefaults.record = false;
      # Fail closed unless the runtime environment supplies the listener URL.
      paths.camera.source = "srt://";
    }
  );
  checkSource = pkgs.writeText "lenovo-camera-source.awk" ''
    function fail(message) {
      print message " (" file ")" > "/dev/stderr"
      exit 1
    }

    BEGIN {
      if (stat(file, info) != 0 || info["type"] != "file" ||
          info["uid"] != PROCINFO["euid"] || info["pmode"] != "-rw-------")
        fail("Expected a user-owned source.env with mode 0600")

      source = "MTX_PATHS_CAMERA_SOURCE"
      for (key in ENVIRON)
        if (key != source && key ~ /^(RTSP|MTX)_/)
          fail("Unexpected MediaMTX environment override")

      if (!match(ENVIRON[source], "^srt://(([0-9]{1,3}[.]){3}[0-9]{1,3}):8890[?]passphrase=[0123456789abcdef]{48}$", url))
        fail("Expected an SRT URL with a private IPv4 address, port 8890 and a 48-character hex passphrase")

      split(url[1], ip, "[.]")
      for (i = 1; i <= 4; i++)
        if (ip[i] > 255 || ip[i] ~ /^0[0-9]/)
          fail("Invalid phone IPv4 address")

      if (!(ip[1] == 10 || (ip[1] == 172 && ip[2] >= 16 && ip[2] <= 31) ||
            (ip[1] == 192 && ip[2] == 168)))
        fail("The phone must use a private Wi-Fi IPv4 address")
    }
  '';
in
{
  systemd.user.services.lenovo-camera = {
    Unit.Description = "Pull the phone camera into Lenovo's local player";
    Service = {
      Type = "exec";
      EnvironmentFile = sourceFile;
      ExecStartPre = "${lib.getExe pkgs.gawk} -l filefuncs -v ${lib.escapeShellArg "file=${sourceFile}"} -f ${checkSource}";
      ExecStart = "${lib.getExe pkgs.mediamtx} ${mediaConfig}";
      LimitCORE = 0;
      NoNewPrivileges = true;
    };
  };
}
