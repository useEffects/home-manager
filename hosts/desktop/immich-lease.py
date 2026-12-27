import http.client
import json
import os
import re
import signal
import sys
import time
from pathlib import Path
from uuid import uuid4


POLL_INTERVAL = 5
READY_TIMEOUT = 60
DRAIN_TIMEOUT = 55 * 60
QUEUE_COUNTS = ("pending", "active", "failed", "interrupted")


class LeaseError(Exception):
    pass


class Lease:
    def __init__(self):
        self.id = f"{os.environ['GITHUB_RUN_ID']}:{uuid4().hex}"
        credentials = Path(os.environ["CREDENTIALS_DIRECTORY"])
        token = (credentials / "lease-token").read_text().strip()
        if not re.fullmatch(r"[!-~]+", token):
            raise LeaseError("The lease credential must be a raw bearer token")
        self.headers = {"Authorization": f"Bearer {token}"}
        self.body = json.dumps({"id": self.id})
        self.host = os.environ["APRILIA_MAYZEE_ADDRESS"]
        self.port = int(os.environ["APRILIA_LEASE_PORT"])
        self.source = (os.environ["APRILIA_ADDRESS"], 0)

    def request(self, method, expected):
        connection = http.client.HTTPConnection(
            self.host, self.port, timeout=3, source_address=self.source
        )
        headers = self.headers
        body = None
        if method != "GET":
            headers = {**headers, "Content-Type": "application/json"}
            body = self.body
        try:
            connection.request(method, "/lease", body, headers)
            with connection.getresponse() as response:
                if method == "GET" and response.status == 503:
                    return None
                if response.status != expected:
                    raise LeaseError(
                        f"Mayzee {method} returned HTTP {response.status}"
                    )
                return response.read(16384) if method == "GET" else None
        except (OSError, http.client.HTTPException) as error:
            raise LeaseError(f"Mayzee {method} failed: {error}") from error
        finally:
            connection.close()

    def status(self):
        data = self.request("GET", 200)
        if data is None:
            return None
        state = json.loads(data)
        if not (
            isinstance(state, dict)
            and "id" in state
            and (state["id"] is None or isinstance(state["id"], str))
            and isinstance(state.get("paused"), bool)
            and all(
                type(state.get(key)) is int and state[key] >= 0
                for key in QUEUE_COUNTS
            )
        ):
            raise LeaseError("Mayzee returned an invalid lease status")
        return state

    def renew(self):
        self.request("PUT", 200)

    def release(self):
        self.request("DELETE", 204)


def wait_for_status(lease):
    deadline = time.monotonic() + READY_TIMEOUT
    while time.monotonic() < deadline:
        state = lease.status()
        if state is not None:
            return state
        time.sleep(POLL_INTERVAL)
    raise LeaseError("Mayzee queue verification timed out")


def wait_for_drain(lease, baseline):
    last_ready = time.monotonic()
    deadline = last_ready + DRAIN_TIMEOUT
    last_counts = None
    empty = False
    while time.monotonic() < deadline:
        started = time.monotonic()
        state = lease.status()
        if state is not None:
            if state["id"] != lease.id:
                raise LeaseError("Mayzee no longer holds this run's lease")
            for key in ("failed", "interrupted"):
                if state[key] > baseline[key]:
                    raise LeaseError(f"Mayzee reported newly {key} ML work")
            if not state["paused"]:
                last_ready = started
                counts = (state["pending"], state["active"])
                if counts != last_counts:
                    print(
                        f"Immich ML: pending={counts[0]} active={counts[1]}",
                        flush=True,
                    )
                    last_counts = counts
                if empty and counts == (0, 0):
                    return
                empty = counts == (0, 0)
            else:
                empty = False
        else:
            empty = False
        if time.monotonic() - last_ready >= READY_TIMEOUT:
            raise LeaseError("Mayzee could not keep the ML queues ready")
        time.sleep(max(0, started + POLL_INTERVAL - time.monotonic()))
        lease.renew()
    raise LeaseError("Immich ML drain timed out; remaining work stays queued")


def drain():
    lease = Lease()
    baseline = wait_for_status(lease)
    if baseline["id"] is not None:
        raise LeaseError("Mayzee already has an active ML lease")
    lease.renew()
    completed = False
    try:
        wait_for_drain(lease, baseline)
        completed = True
    finally:
        try:
            lease.release()
        except LeaseError as error:
            if completed:
                raise
            print(
                f"Could not release the ML lease: {error}; it will expire",
                file=sys.stderr,
            )
    print("Immich ML queues drained and lease released", flush=True)


def interrupted(signum, _frame):
    raise LeaseError(f"Immich ML drain interrupted by signal {signum}")


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    signal.signal(signal.SIGINT, interrupted)
    try:
        drain()
    except (LeaseError, OSError, ValueError, KeyError) as error:
        sys.exit(f"Immich ML drain failed: {error}")
