"use strict";

const byId = (id) => document.getElementById(id);
const password = byId("password");
const facing = byId("facing");
const mic = byId("mic");
const start = byId("start");
const stop = byId("stop");
const status = byId("status");
const preview = byId("preview");
const share = byId("share");
const viewer = byId("viewer-url");
const copyStatus = byId("copy-status");
let active;

function stopStream(session, message) {
  if (!session || active !== session) return;
  active = undefined;
  deleteResource(session.resource);
  session.peer?.close();
  session.stream?.getTracks().forEach((track) => track.stop());
  preview.srcObject = null;
  preview.hidden = share.hidden = stop.hidden = true;
  viewer.value = "";
  password.disabled = facing.disabled = mic.disabled = start.disabled = false;
  status.textContent = message;
}

function deleteResource(resource) {
  if (!resource) return;
  fetch(resource, { method: "DELETE", keepalive: true }).then((response) => {
    if (!response.ok && response.status !== 404) throw new Error(`HTTP ${response.status}`);
  }).catch((error) => console.warn("Could not close the WHIP session", error));
}

function gatherIce(peer) {
  if (peer.iceGatheringState === "complete") return Promise.resolve();
  return new Promise((resolve, reject) => {
    const timeout = setTimeout(() => finish(new Error("Network setup timed out.")), 5000);
    const change = () => {
      if (peer.iceGatheringState === "complete") finish();
      if (peer.connectionState === "closed") finish(new Error("Stream stopped."));
    };
    const finish = (error) => {
      clearTimeout(timeout);
      peer.removeEventListener("icegatheringstatechange", change);
      if (error) reject(error);
      else resolve();
    };
    peer.addEventListener("icegatheringstatechange", change);
  });
}

byId("publisher").addEventListener("submit", async (event) => {
  event.preventDefault();
  if (active) return;

  if (!navigator.mediaDevices?.getUserMedia || !window.RTCRtpSender?.getCapabilities) {
    status.textContent = "Camera streaming requires HTTPS and a current browser.";
    return;
  }
  const h264 = RTCRtpSender.getCapabilities("video")?.codecs.filter(
    (codec) => codec.mimeType.toLowerCase() === "video/h264"
  );
  if (!h264?.length || !window.RTCRtpTransceiver?.prototype.setCodecPreferences) {
    status.textContent = "This browser cannot publish H.264. Try current Safari or Chrome.";
    return;
  }

  const credentials = btoa(`publisher:${password.value}`);
  const id = Array.from(crypto.getRandomValues(new Uint8Array(16)),
    (byte) => byte.toString(16).padStart(2, "0")).join("");
  const session = {};
  active = session;
  password.disabled = facing.disabled = mic.disabled = start.disabled = true;
  stop.hidden = false;
  status.textContent = "Waiting for camera permission…";
  copyStatus.textContent = "";

  try {
    const stream = await navigator.mediaDevices.getUserMedia({
      video: {
        facingMode: { ideal: facing.value },
        width: { ideal: 1920 },
        height: { ideal: 1080 },
        frameRate: { ideal: 30, max: 30 }
      },
      audio: mic.checked
    });
    if (active !== session) {
      stream.getTracks().forEach((track) => track.stop());
      return;
    }
    session.stream = stream;
    preview.srcObject = stream;
    preview.hidden = false;
    status.textContent = "Connecting to the stream server…";

    const peer = new RTCPeerConnection();
    session.peer = peer;
    for (const track of stream.getTracks()) {
      track.addEventListener("ended", () => stopStream(session, "The camera or microphone stopped."));
      const video = track.kind === "video";
      const transceiver = peer.addTransceiver(track, {
        direction: "sendonly",
        streams: [stream],
        sendEncodings: [{ maxBitrate: video ? 8_000_000 : 128_000 }]
      });
      if (video) {
        track.contentHint = "detail";
        transceiver.setCodecPreferences(h264);
      }
    }
    peer.addEventListener("connectionstatechange", () => {
      if (active !== session) return;
      if (peer.connectionState === "connected") {
        const link = new URL(`/watch/${id}/`, location.origin);
        link.port = "8445";
        viewer.value = link.href;
        password.value = "";
        share.hidden = false;
        const { width, height } = stream.getVideoTracks()[0].getSettings();
        status.textContent = width && height ? `Live · Camera ${width} × ${height}` : "Live";
      } else if (peer.connectionState === "failed") {
        stopStream(session, "The stream lost its connection. Check network access and try again.");
      } else if (peer.connectionState === "disconnected") {
        status.textContent = "Stream connection interrupted…";
      }
    });

    await peer.setLocalDescription(await peer.createOffer());
    await gatherIce(peer);
    if (active !== session) return;
    const response = await fetch(`/camera/whip?${id}`, {
      method: "POST",
      headers: {
        "Authorization": `Basic ${credentials}`,
        "Content-Type": "application/sdp"
      },
      body: peer.localDescription.sdp,
      signal: AbortSignal.timeout(15000)
    });
    if (response.status === 401) throw new Error("The publisher password is incorrect.");
    if (response.status !== 201) throw new Error(`The server could not start the stream (HTTP ${response.status}).`);

    const resource = new URL(response.headers.get("Location"), location.origin);
    if (resource.origin !== location.origin || !/^\/camera\/whip\/[0-9a-f-]{36}$/.test(resource.pathname)) {
      throw new Error("The server did not return a valid stream session.");
    }
    session.resource = resource;
    if (active !== session) {
      deleteResource(resource);
      return;
    }
    await peer.setRemoteDescription({ type: "answer", sdp: await response.text() });
  } catch (error) {
    stopStream(session, error.name === "NotAllowedError"
      ? "Camera permission was denied. Allow camera access and try again."
      : `Could not go live. ${error.message}`);
  }
});

stop.addEventListener("click", () => stopStream(active, "Stream stopped. The viewer link expires."));
window.addEventListener("pagehide", () => {
  if (active) stopStream(active, "Camera is off.");
});
byId("copy").addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(viewer.value);
    copyStatus.textContent = "Viewer link copied.";
  } catch {
    viewer.select();
    copyStatus.textContent = "Clipboard unavailable. Copy the selected link.";
  }
});
