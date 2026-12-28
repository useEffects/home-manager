"use strict";

const { createHash, timingSafeEqual } = require("node:crypto");
const { readFile } = require("node:fs/promises");
const { createServer } = require("node:http");
const { join } = require("node:path");
const { Queue } = require(process.env.BULLMQ_MODULE);

// These names and prefix match Immich 3.4.3. Recognition shares the face backlog.
const queueNames = ["smartSearch", "faceDetection", "facialRecognition", "ocr"];
const pendingTypes = ["waiting", "paused", "delayed", "prioritized", "waiting-children"];
const leaseMs = 30_000;
const tickMs = 2_000;
const httpTimeoutMs = 1_500;
const pingGraceMs = 10_000;
const timedOut = Symbol("HTTP timeout");
const failedMetric =
  /^immich_jobs_(?:smart_search|asset_detect_faces|facial_recognition|ocr)(?:_queue_all)?_failed_total(?:\{[^}]*\})?\s+([0-9]+)(?:\s|$)/gm;

const queues = queueNames.map((name) => {
  const queue = new Queue(name, {
    prefix: "immich_bull",
    connection: {
      path: process.env.REDIS_SOCKET,
      connectTimeout: 2_000,
      commandTimeout: 2_000,
      enableOfflineQueue: false,
      retryStrategy: () => null,
    },
  });
  queue.on("error", (error) => console.error(`Redis (${name}):`, error.message));
  return queue;
});

function setPaused(paused) {
  return Promise.all(queues.map((queue) => (paused ? queue.pause() : queue.resume())));
}

async function queueStatus() {
  const statuses = await Promise.all(
    queues.map(async (queue) => {
      const [paused, counts] = await Promise.all([
        queue.isPaused(),
        queue.getJobCounts(...pendingTypes, "active", "failed"),
      ]);
      return {
        paused,
        pending: pendingTypes.reduce((total, type) => total + counts[type], 0),
        active: counts.active,
        failed: counts.failed,
      };
    }),
  );
  return {
    allPaused: statuses.every(({ paused }) => paused),
    allRunning: statuses.every(({ paused }) => !paused),
    pending: statuses.reduce((total, queue) => total + queue.pending, 0),
    active: statuses.reduce((total, queue) => total + queue.active, 0),
    failed: statuses.reduce((total, queue) => total + queue.failed, 0),
  };
}

async function localFetch(url) {
  try {
    const response = await fetch(url, {
      redirect: "error",
      signal: AbortSignal.timeout(httpTimeoutMs),
      // A stale keep-alive reset is indistinguishable from an outage to the gate.
      headers: { connection: "close" },
    });
    if (response.ok) {
      return await response.text();
    }
    await response.body?.cancel();
  } catch (error) {
    if (error instanceof DOMException && error.name === "TimeoutError") {
      return timedOut;
    }
    if (!(error instanceof TypeError || error instanceof DOMException)) {
      throw error;
    }
  }
  return null;
}

async function readId(request) {
  const length = Number(request.headers["content-length"]);
  if (!Number.isInteger(length) || length < 1 || length > 512) {
    return null;
  }
  const body = [];
  for await (const chunk of request) {
    body.push(chunk);
  }
  try {
    const id = JSON.parse(Buffer.concat(body).toString())?.id;
    return typeof id === "string" && /^[A-Za-z0-9._:-]{1,128}$/.test(id) ? id : null;
  } catch (error) {
    if (!(error instanceof SyntaxError)) {
      throw error;
    }
    return null;
  }
}

function reply(response, status, json) {
  response.writeHead(status, {
    "cache-control": "no-store",
    "connection": "close",
    "content-type": "application/json",
  });
  response.end(json === undefined ? undefined : JSON.stringify(json));
}

function fatal(error) {
  console.error("Immich queue gate failed; stopping Immich rather than leaving the queues unguarded:", error);
  process.exit(1);
}

async function serve() {
  const token = (await readFile(join(process.env.CREDENTIALS_DIRECTORY, "lease-token"), "utf8")).trim();
  if (!/^[A-Za-z0-9_-]{32,128}$/.test(token)) {
    throw new Error("lease-token must be 32 to 128 base64url characters");
  }
  const digest = (value) => createHash("sha256").update(value).digest();
  const expected = digest(`Bearer ${token}`);
  const pingUrl = new URL("/ping", process.env.ML_URL);
  const current = () => (lease && performance.now() < lease.until ? lease : null);

  let lease = null;
  let expiryTimer;
  let releasing = false;
  let updating = null;
  let snapshot = null;
  let previouslyRunning = false;
  let previousActive = 0;
  let interrupted = 0;
  let failed = 0;
  let lastBullFailures = 0;
  let lastHandlerFailures = 0;
  let previousReason;
  let lastHealthyPing;

  async function reconcile() {
    const holder = current();
    const [ping, metrics, before] = await Promise.all([
      holder ? localFetch(pingUrl) : null,
      localFetch(process.env.METRICS_URL),
      queueStatus(),
    ]);
    const now = performance.now();
    if (ping === "pong") lastHealthyPing = { holder, at: now };
    // Cold model loading can briefly stall /ping while already leased jobs succeed.
    const mlHealthy = ping === "pong" || (
      ping === timedOut && previouslyRunning && lastHealthyPing?.holder === holder &&
      now - lastHealthyPing.at < pingGraceMs
    );
    const metricsAvailable = typeof metrics === "string";
    let reason =
      !holder || holder !== current() ? "no active lease" :
      !mlHealthy ? "Aprilia ML health check failed" :
      !metricsAvailable ? "Immich job telemetry unavailable" : null;
    let status = before;
    if (reason === null ? !before.allRunning : !before.allPaused) {
      await setPaused(reason !== null);
      status = await queueStatus();
    }
    if (reason === null && holder !== current()) {
      reason = "no active lease";
      await setPaused(true);
      status = await queueStatus();
    }
    if (reason === null ? !status.allRunning : !status.allPaused) {
      throw new Error("unexpected BullMQ pause state after reconciliation");
    }

    if (reason !== null && previouslyRunning && Math.max(previousActive, before.active, status.active) > 0) {
      interrupted += 1;
      console.error(`Immich ML paused with jobs in flight (${reason}); inspect Immich failures before retrying`);
    }
    if (reason !== previousReason) {
      console.log(reason === null ? "Immich ML queues resumed" : `Immich ML queues paused: ${reason}`);
      previousReason = reason;
    }
    previouslyRunning = reason === null;
    previousActive = status.active;

    failed += status.failed < lastBullFailures ? status.failed : status.failed - lastBullFailures;
    lastBullFailures = status.failed;
    if (metricsAvailable) {
      // Immich catches handler errors before BullMQ can mark the job failed.
      const errors = [...metrics.matchAll(failedMetric)].reduce((sum, match) => sum + Number(match[1]), 0);
      failed += errors < lastHandlerFailures ? errors : errors - lastHandlerFailures;
      lastHandlerFailures = errors;
    }
    snapshot = !metricsAvailable ? null : {
      holder: reason === null ? holder : null,
      at: performance.now(),
      pending: status.pending,
      active: status.active,
      failed,
      interrupted,
    };
  }

  const refresh = () => {
    updating ??= reconcile().finally(() => { updating = null; });
    return updating;
  };
  const refreshAfterCurrent = () => (updating ?? Promise.resolve()).then(refresh);
  const kick = () => { void refreshAfterCurrent().catch(fatal); };

  const handle = async (request, response) => {
    if (request.url !== "/lease") {
      return reply(response, 404);
    }
    if (!timingSafeEqual(digest(request.headers.authorization ?? ""), expected)) {
      return reply(response, 401);
    }
    if (request.method === "GET") {
      if (!snapshot || performance.now() - snapshot.at > 3 * tickMs) {
        return reply(response, 503);
      }
      const holder = current();
      return reply(response, 200, {
        id: holder?.id ?? null,
        paused: !holder || snapshot.holder !== holder,
        pending: snapshot.pending,
        active: snapshot.active,
        failed: snapshot.failed,
        interrupted: snapshot.interrupted,
      });
    }
    if (!["PUT", "DELETE"].includes(request.method)) {
      return reply(response, 405);
    }
    const id = await readId(request);
    if (!id) {
      return reply(response, 400);
    }
    const holder = current();
    if (releasing || (holder && holder.id !== id)) {
      return reply(response, 409);
    }
    clearTimeout(expiryTimer);
    if (request.method === "PUT") {
      lease = holder ?? { id, until: 0 };
      lease.until = performance.now() + leaseMs;
      expiryTimer = setTimeout(kick, leaseMs);
      if (!holder) {
        kick();
      }
      return reply(response, 200, { id, ttlSeconds: leaseMs / 1_000 });
    }

    lease = null;
    releasing = true;
    try {
      await refreshAfterCurrent();
      return reply(response, 204);
    } finally {
      releasing = false;
    }
  };

  await refresh();
  setInterval(() => { void refresh().catch(fatal); }, tickMs);
  const server = createServer(
    { requestTimeout: 5_000, headersTimeout: 5_000, connectionsCheckingInterval: 1_000, maxHeaderSize: 2_048 },
    (request, response) => {
      void handle(request, response).catch((error) => {
        if (request.aborted) {
          return;
        }
        reply(response, 503);
        fatal(error);
      });
    },
  );
  server.on("error", fatal);
  server.listen(Number(process.env.LEASE_PORT), process.env.LEASE_HOST);
}

async function main() {
  await Promise.all(queues.map((queue) => queue.waitUntilReady()));
  if (process.argv[2] === "pause") {
    await setPaused(true);
    await Promise.all(queues.map((queue) => queue.close()));
  } else {
    await serve();
  }
}

void main().catch(fatal);
