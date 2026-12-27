# Live camera and rewind

Import `../rewind.nix` in the homelab system and add
`logins/rewind-publisher` to its encrypted SOPS file. Use a random password of
32–128 base64url characters. The publisher user is `publisher`; the web page
fills in the username. The password is supplied to MediaMTX at runtime, not
stored in the Nix store or embedded in the page.

The public hostname needs to resolve to the VM outside the tailnet. Caddy serves
publisher HTTPS on TCP 8446 and viewer HTTPS on TCP 8445 using the homelab's
certificate. Allow those ports and UDP 8189 for the WebRTC media in Azure when
opening the service. The module opens the same ports in NixOS. RTSP, raw WHIP
HTTP and raw HLS HTTP stay on loopback; only the ingest service can write to
the HLS backend. SSH is unchanged.

1. Open `https://<homelab-domain>:8446/` on the phone. Enter the password,
   choose the front or back camera, opt in to the microphone if wanted, and
   press **Start stream**. The camera only starts after this action.
2. When it says **Live**, send **Copy link** to viewers. The address contains
   a fresh, unlisted token for this broadcast and requires no viewer account.
   Anyone who gets that link can watch while the broadcast is live.
3. Viewers can pause, scrub, skip back 5 or 10 seconds, or use **Go Live**.
   A late viewer or refreshed page sees the same rolling history. There may
   be several seconds of delay at the live edge.
4. Press **Stop stream** on the phone to shut off the camera and retire the
   link. New playback stops being available immediately. MediaMTX lets
   already-open HLS sessions finish for up to 30 seconds, then drops them.
   Nothing is recorded or available for replay after that.

The publisher requests 1080p at 30 fps and allows up to 8 Mb/s for H.264.
Actual resolution and bitrate depend on the phone, browser and connection.
WebRTC video is lossy, but the VM copies it to HLS without re-encoding. If
enabled, the microphone's WebRTC audio is converted to AAC for HLS players.

Only one publisher can hold the camera slot. MediaMTX keeps 60 complete HLS
segments plus the current segment in RAM (normally about two minutes with
two-second keyframes; longer if the browser sends them farther apart). The
per-segment limit is 4 MB and the history uses no disk. Ingest and playback
are capped at 384 MiB and 512 MiB of RAM, respectively.
