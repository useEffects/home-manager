"use strict";

const assert = require("node:assert/strict");
const { execFile, spawn } = require("node:child_process");
const { once } = require("node:events");
const { mkdtemp, rm, stat, writeFile } = require("node:fs/promises");
const { createServer } = require("node:http");
const { tmpdir } = require("node:os");
const { join } = require("node:path");
const { setTimeout: delay } = require("node:timers/promises");
const { promisify } = require("node:util");
const { test } = require("node:test");

const { Queue, Worker } = require(process.env.BULLMQ_MODULE);
const run = promisify(execFile);
const controller = join(__dirname, "immich-queue.cjs");

async function until(check, timeout = 7_000) {
  const deadline = performance.now() + timeout;
  do {
    const value = await check();
    if (value) {
      return value;
    }
    await delay(50);
  } while (performance.now() < deadline);
  assert.fail("Timed out waiting for queue state");
}

async function stop(child) {
  if (child.exitCode === null && child.signalCode === null) {
    const exited = once(child, "exit");
    child.kill();
    await exited;
  }
}

test("durable pause preserves the ML backlog and only opens under a healthy lease", { timeout: 60_000 }, async (t) => {
  const work = await mkdtemp(join(tmpdir(), "mayzee-queue-"));
  const socket = join(work, "redis.sock");
  const startRedis = () => spawn(process.env.REDIS_SERVER_BIN, [
    "--port", "0", "--unixsocket", socket, "--dir", work, "--appendonly", "yes",
  ], { stdio: ["ignore", "ignore", "inherit"] });
  const waitForRedis = () => until(async () => {
    try {
      return (await stat(socket)).isSocket();
    } catch (error) {
      if (error.code !== "ENOENT") throw error;
      return false;
    }
  });

  let redis = startRedis();
  let finishJob;
  let gate;
  let fixture;
  let worker;
  const queries = [];
  t.after(async () => {
    finishJob?.();
    await worker?.close();
    if (gate) await stop(gate);
    await Promise.all(queries.map((queue) => queue.close()));
    fixture?.closeAllConnections();
    fixture?.close();
    await stop(redis);
    await rm(work, { recursive: true, force: true });
  });
  await waitForRedis();

  const opts = { prefix: "immich_bull", connection: { path: socket } };
  const makeQueue = (name) => {
    const queue = new Queue(name, opts);
    queries.push(queue);
    return queue;
  };
  const search = makeQueue("smartSearch");
  const faces = makeQueue("faceDetection");
  const thumbnails = makeQueue("thumbnailGeneration");
  await search.add("block-until-released", {});
  await faces.addBulk(Array.from({ length: 1_250 }, () => ({ name: "queued", data: {} })));
  await faces.add("priority", {}, { priority: 1 });
  await faces.add("queued-later", {}, { delay: 120_000 });

  let healthy = false;
  let stallPing = false;
  let timedOutPings = 0;
  let healthyPings = 0;
  let handlerErrors = 0;
  const pingSockets = new WeakSet();
  fixture = createServer((request, response) => {
    if (request.url === "/ping") {
      if (pingSockets.has(request.socket)) {
        request.socket.destroy();
        return;
      }
      pingSockets.add(request.socket);
      if (stallPing) {
        response.once("close", () => { timedOutPings += 1; });
        return;
      }
      if (healthy) healthyPings += 1;
      response.writeHead(healthy ? 200 : 503).end(healthy ? "pong" : "");
    } else {
      response.end(`immich_jobs_smart_search_failed_total ${handlerErrors}\nimmich_jobs_thumbnail_generation_failed_total 99\n`);
    }
  }).listen(0, "127.0.0.1");
  await once(fixture, "listening");
  const origin = `http://127.0.0.1:${fixture.address().port}`;

  const reserved = createServer().listen(0, "127.0.0.1");
  await once(reserved, "listening");
  const leasePort = reserved.address().port;
  await new Promise((resolve) => reserved.close(resolve));

  const token = "mayzee-validator-token-0123456789";
  await writeFile(join(work, "lease-token"), token, { mode: 0o600 });
  const env = {
    ...process.env,
    REDIS_SOCKET: socket,
    ML_URL: origin,
    METRICS_URL: `${origin}/metrics`,
    LEASE_HOST: "127.0.0.1",
    LEASE_PORT: `${leasePort}`,
    CREDENTIALS_DIRECTORY: work,
  };
  const pause = () => run(process.execPath, [controller, "pause"], { env });
  await pause();
  assert.equal(await search.isPaused(), true);
  assert.equal(await thumbnails.isPaused(), false);

  gate = spawn(process.execPath, [controller], { env, stdio: "inherit" });
  const call = (method = "GET", id, auth = token) => fetch(`http://127.0.0.1:${leasePort}/lease`, {
    method,
    headers: { authorization: `Bearer ${auth}` },
    body: id === undefined ? undefined : JSON.stringify({ id }),
    signal: AbortSignal.timeout(5_000),
  });
  const status = async () => {
    try {
      const result = await call();
      return result.ok ? await result.json() : null;
    } catch (error) {
      if (error.cause?.code === "ECONNREFUSED") return null;
      throw error;
    }
  };
  assert.deepEqual(await until(status), {
    id: null, paused: true, pending: 1_253, active: 0, failed: 0, interrupted: 0,
  });
  assert.equal((await call("PUT", "run", "invalid")).status, 401);
  const grant = await call("PUT", "run");
  assert.equal(grant.status, 200);
  assert.deepEqual(await grant.json(), { id: "run", ttlSeconds: 30 });
  assert.equal((await call("DELETE", "another-run")).status, 409);
  assert.equal(await search.isPaused(), true);

  worker = new Worker("smartSearch", () => new Promise((resolve) => { finishJob = resolve; }), opts);
  healthy = true;
  await until(async () => (await status())?.active === 1);
  await until(() => healthyPings >= 3);
  assert.equal(await search.isPaused(), false, "stale keep-alive resets must not stop healthy inference");
  assert.equal((await status()).interrupted, 0);
  stallPing = true;
  await until(() => timedOutPings > 0);
  await delay(250);
  assert.equal(await search.isPaused(), false, "brief cold-start timeout must not interrupt a running lease");
  assert.equal((await status()).interrupted, 0);

  healthy = false;
  stallPing = false;
  await until(async () => (await status())?.interrupted === 1);
  assert.equal(await search.isPaused(), true);
  assert.equal((await status()).pending, 1_252);
  handlerErrors += 1;
  finishJob();
  await until(async () => (await status())?.failed === 1);

  healthy = true;
  await until(async () => (await status())?.paused === false);
  assert.equal((await call("DELETE", "run")).status, 204);
  assert.equal(await search.isPaused(), true, "release must acknowledge an applied pause");

  const started = performance.now();
  assert.equal((await call("PUT", "expires")).status, 200);
  await until(async () => !(await faces.isPaused()));
  await until(() => faces.isPaused(), 32_000);
  assert.ok(performance.now() - started < 33_500, "expired lease must fail closed");
  assert.equal((await status()).id, null);
  assert.equal((await status()).pending, 1_252);

  // Exercise the same transition systemd uses after a guard crash during a lease.
  assert.equal((await call("PUT", "crash")).status, 200);
  await until(async () => !(await faces.isPaused()));
  await stop(gate);
  await pause();
  assert.equal(await faces.isPaused(), true);
  assert.equal(await faces.count() + (await faces.getJobCounts("paused")).paused, 1_252);

  await worker.close();
  worker = undefined;
  await Promise.all(queries.splice(0).map((queue) => queue.close()));
  await stop(redis);
  redis = startRedis();
  await waitForRedis();
  const restored = makeQueue("faceDetection");
  assert.equal(await restored.isPaused(), true);
  const { waiting, paused, prioritized, delayed } =
    await restored.getJobCounts("waiting", "paused", "prioritized", "delayed");
  assert.equal(waiting + paused, 1_250);
  assert.equal(prioritized, 1);
  assert.equal(delayed, 1);
});
