import base64
import http.client
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *_args, **_kwargs):
        return None


opener = build_opener(ProxyHandler({}), NoRedirect())


def request(method, path, *, data=None, auth=None, expected=(200,)):
    headers = {}
    body = None
    if data is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(data).encode()
    if auth is not None:
        headers["Authorization"] = "Basic " + base64.b64encode(
            f"{auth[0]}:{auth[1]}".encode()
        ).decode()
    req = Request(os.environ["APP_URL"] + path, body, headers, method=method)
    try:
        with opener.open(req, timeout=4) as response:
            status, payload = response.status, response.read()
    except HTTPError as error:
        status, payload = error.code, b""
        error.close()
    if status not in expected:
        raise RuntimeError(f"{method} {path} returned HTTP {status}")
    return (status, json.loads(payload) if payload else None)


def wait_for(path):
    deadline = time.monotonic() + 90
    while True:
        try:
            status, value = request("GET", path, expected=(200, 502, 503))
            if status == 200:
                return value
        except (URLError, TimeoutError, http.client.RemoteDisconnected):
            pass  # Startup can briefly refuse or close the connection.
        if time.monotonic() >= deadline:
            raise RuntimeError(f"{path} did not become ready before timeout")
        time.sleep(1)


def password():
    value = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().rstrip("\n")
    if len(value) < 16 or not value.isprintable():
        raise RuntimeError("the password file needs at least 16 printable characters")
    return value


def immich():
    status = wait_for("/api/server/config")
    if status.get("isInitialized") is True:
        return
    if status.get("isInitialized") is not False:
        raise RuntimeError("Immich did not report whether initial setup is available")
    request(
        "POST",
        "/api/auth/admin-sign-up",
        data={"name": "Mayzee admin", "email": os.environ["ADMIN_EMAIL"], "password": password()},
        expected=(201,),
    )
    print("Initialized the local Immich administrator.")


def initialize_gitea_admin(owner, auth):
    status, user = request("GET", "/api/v1/user", auth=auth, expected=(200, 401))
    pending = Path(os.environ["STATE_DIRECTORY"]) / "pending-password"
    if status == 401:
        if not pending.exists():
            # Keep the real password out of both argv and Gitea CLI output.
            result = subprocess.run(
                [
                    os.environ["GITEA_COMMAND"], "admin", "user", "create",
                    "--admin", "--username", owner, "--email", os.environ["ADMIN_EMAIL"],
                    "--random-password", "--random-password-length", "40",
                    "--must-change-password=false",
                ],
                capture_output=True,
                text=True,
                check=False,
                timeout=25,
            )
            if result.returncode != 0:
                raise RuntimeError(
                    f"Gitea admin creation exited {result.returncode}; if the owner exists, "
                    "ensure the provisioned file matches its password"
                )
            generated = re.search(r"^generated random password is '(.*)'$", result.stdout, re.MULTILINE)
            if generated is None:
                raise RuntimeError("Gitea did not return the expected temporary bootstrap credential")
            with pending.open("x") as file:
                file.write(generated[1])
        request(
            "PATCH", f"/api/v1/admin/users/{owner}",
            data={"password": auth[1], "must_change_password": False},
            auth=(owner, pending.read_text()),
        )
        _, user = request("GET", "/api/v1/user", auth=auth)
    if user.get("login") != owner or user.get("is_admin") is not True:
        raise RuntimeError("the Gitea bootstrap credential is not for the configured site admin")
    pending.unlink(missing_ok=True)


def gitea():
    owner = os.environ["GITEA_OWNER"]
    repo = os.environ["GITEA_REPOSITORY"]
    auth = (owner, password())
    wait_for("/api/healthz")
    initialize_gitea_admin(owner, auth)

    repo_path = f"/api/v1/repos/{owner}/{repo}"
    status, repository = request("GET", repo_path, auth=auth, expected=(200, 404))
    if status == 404:
        _, repository = request(
            "POST", f"/api/v1/admin/users/{owner}/repos",
            data={"name": repo, "private": True, "auto_init": False, "default_branch": "main"},
            auth=auth, expected=(201,),
        )
    if (
        repository.get("private") is not True
        or repository.get("default_branch") != "main"
        or repository.get("owner", {}).get("login") != owner
        or repository.get("mirror") is not False
        or repository.get("fork") is not False
    ):
        raise RuntimeError("the Actions repository must be private, owned by the configured admin, and use main")

    if repository.get("has_actions") is not True or repository.get("has_pull_requests") is not False:
        request(
            "PATCH", repo_path,
            data={"has_actions": True, "has_pull_requests": False},
            auth=auth,
        )

    rule = {
        "enable_push": True,
        "enable_push_whitelist": True,
        "push_whitelist_usernames": [owner],
        "push_whitelist_teams": [],
        "push_whitelist_deploy_keys": False,
        "enable_force_push": False,
    }
    rules = f"{repo_path}/branch_protections"
    status, existing = request("GET", f"{rules}/main", auth=auth, expected=(200, 404))
    if status == 404:
        request("POST", rules, data={"rule_name": "main", **rule}, auth=auth, expected=(201,))
    elif any(existing.get(key) != value for key, value in rule.items()):
        request("PATCH", f"{rules}/main", data=rule, auth=auth)
    print(f"Ready: private Gitea Actions repository {owner}/{repo} with protected main.")


if __name__ == "__main__":
    try:
        {"gitea": gitea, "immich": immich}[sys.argv[1]]()
    except (ValueError, OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(f"Mayzee bootstrap: {error}")
