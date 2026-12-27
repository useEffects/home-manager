"use strict";

const byId = (id) => document.getElementById(id);
const watch = /^\/watch\/([0-9a-f]{32})\/?$/.exec(location.pathname);

if (watch) {
  showPlayer(`/live/${watch[1]}/index.m3u8`);
} else {
  byId("status").textContent = "This viewer link is invalid.";
}

function showPlayer(playlist) {
  const video = byId("video");
  const position = byId("position");
  const offset = byId("offset");
  const play = byId("play");
  const back5 = byId("back-5");
  const back10 = byId("back-10");
  const goLive = byId("go-live");
  const sound = byId("sound");
  const retry = byId("retry");
  const status = byId("status");
  let hls;
  let connected = false;
  let offline = true;
  let scrubPosition = null;
  let waitUntil;

  function bounds() {
    if (offline || !video.seekable.length) return null;
    const details = hls?.latestLevelDetails;
    const last = video.seekable.length - 1;
    const oldest = details?.fragmentStart ?? video.seekable.start(last);
    const edge = video.seekable.end(last);
    const live = hls?.liveSyncPosition ?? edge - 0.25;
    return { oldest, live: Math.max(oldest, Math.min(live, edge)) };
  }

  function render() {
    const range = bounds();
    play.disabled = sound.disabled = offline || !connected;
    position.disabled = back5.disabled = back10.disabled = goLive.disabled = !range || range.live <= range.oldest;
    play.textContent = video.paused ? "Play" : "Pause";
    sound.textContent = video.muted ? "Unmute" : "Mute";

    if (!range) {
      offset.textContent = "–";
      position.removeAttribute("aria-valuetext");
      return;
    }
    if (scrubPosition === null) {
      position.min = range.oldest;
      position.max = range.live;
      position.value = Math.max(range.oldest, Math.min(video.currentTime, range.live));
    }
    const behind = Math.max(0, range.live - (scrubPosition ?? video.currentTime));
    const seconds = Math.floor(behind);
    const time = `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
    offset.textContent = seconds < 2 ? "Live" : `−${time}`;
    position.setAttribute("aria-valuetext", seconds < 2 ? "Live" : `${seconds} seconds behind live`);
  }

  function seek(time) {
    const range = bounds();
    if (range) video.currentTime = Math.max(range.oldest, Math.min(time, range.live));
    render();
  }

  function resume() {
    const range = bounds();
    if (range && video.currentTime < range.oldest) seek(range.oldest);
    video.play().catch(() => {
      if (!offline) status.textContent = "Playback is paused. Press Play to resume.";
    });
  }

  function stop(message) {
    offline = true;
    hls?.destroy();
    hls = undefined;
    video.removeAttribute("src");
    video.load();
    scrubPosition = null;
    status.textContent = message;
    retry.hidden = false;
    render();
  }

  function connect() {
    retry.hidden = true;
    connected = false;
    offline = false;
    status.textContent = "Connecting to the live stream…";

    if (window.Hls?.isSupported()) {
      hls = new Hls({
        liveDurationInfinity: true,
        liveSyncDurationCount: 2,
        backBufferLength: 10,
        maxBufferLength: 10
      });
      hls.on(Hls.Events.LEVEL_UPDATED, render);
      hls.on(Hls.Events.ERROR, (_event, error) => {
        const code = error.response?.code;
        const missingPlaylist = (code === 404 || (connected && code === 401)) &&
          [Hls.ErrorDetails.MANIFEST_LOAD_ERROR, Hls.ErrorDetails.LEVEL_LOAD_ERROR].includes(error.details);
        if (missingPlaylist && !connected && Date.now() < waitUntil) {
          stop("Waiting for the live stream to start…");
          retry.hidden = true;
          setTimeout(connect, 1000);
        } else if (missingPlaylist) {
          stop(connected ? "The live stream has ended." : "This stream isn't live yet, or the link has expired.");
        } else if (error.fatal) {
          stop("The live stream could not be played.");
        }
      });
      hls.loadSource(playlist);
      hls.attachMedia(video);
    } else if (video.canPlayType("application/vnd.apple.mpegurl")) {
      video.src = playlist;
      video.load();
    } else {
      stop("This browser doesn't support HLS playback.");
    }
    render();
  }

  function start() {
    waitUntil = Date.now() + 15000;
    connect();
  }

  retry.addEventListener("click", start);
  play.addEventListener("click", () => video.paused ? resume() : video.pause());
  sound.addEventListener("click", () => { video.muted = !video.muted; });
  back5.addEventListener("click", () => seek(video.currentTime - 5));
  back10.addEventListener("click", () => seek(video.currentTime - 10));
  goLive.addEventListener("click", () => {
    const range = bounds();
    if (range) seek(range.live);
    resume();
  });
  position.addEventListener("input", () => {
    scrubPosition = position.valueAsNumber;
    render();
  });
  position.addEventListener("change", () => {
    const time = position.valueAsNumber;
    scrubPosition = null;
    seek(time);
  });
  video.addEventListener("loadeddata", () => {
    if (offline || connected) return;
    connected = true;
    status.textContent = "Live stream · Rewind is only available while broadcasting.";
    resume();
  });
  video.addEventListener("ended", () => stop("The live stream has ended."));
  video.addEventListener("error", () => {
    if (!offline) stop("This stream is offline or could not be played.");
  });
  for (const event of ["durationchange", "progress", "timeupdate", "play", "pause", "volumechange"]) {
    video.addEventListener(event, render);
  }
  start();
}
