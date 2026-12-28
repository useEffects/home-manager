import getpass
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import tempfile

import bootstrap


def test_gitea():
    gitea = os.environ["GITEA_BIN"]
    git_dir = str(Path(os.environ["GIT_BIN"]).parent)
    with tempfile.TemporaryDirectory(prefix="mayzee-gitea-") as temp:
        root = Path(temp)
        conf = root / "custom" / "conf"
        conf.mkdir(parents=True)
        for name in ("creds", "state"):
            (root / name).mkdir(mode=0o700)
        password = secrets.token_urlsafe(32)
        (root / "creds" / "password").write_text(password)
        with socket.socket() as reserve:
            reserve.bind(("127.0.0.1", 0))
            port = reserve.getsockname()[1]

        (conf / "app.ini").write_text(f"""\
APP_NAME = Mayzee Bootstrap Check
RUN_USER = {getpass.getuser()}
RUN_MODE = prod
WORK_PATH = {root}
[database]
DB_TYPE = sqlite3
PATH = {root}/gitea.db
[server]
HTTP_ADDR = 127.0.0.1
HTTP_PORT = {port}
DISABLE_SSH = true
SSH_CREATE_AUTHORIZED_KEYS_FILE = false
SSH_CREATE_AUTHORIZED_PRINCIPALS_FILE = false
SSH_ROOT_PATH = {root}/ssh
ROOT_URL = https://gitea.homelab.test/
[security]
INSTALL_LOCK = true
SECRET_KEY = {secrets.token_urlsafe(48)}
INTERNAL_TOKEN = {secrets.token_urlsafe(48)}
[service]
DISABLE_REGISTRATION = true
[repository]
FORCE_PRIVATE = true
[actions]
ENABLED = true
[log]
LEVEL = info
""")
        env = {
            "PATH": f"{git_dir}:/run/current-system/sw/bin:/usr/bin",
            "HOME": str(root),
            "GOMAXPROCS": "2",
            "APP_URL": f"http://127.0.0.1:{port}",
            "ADMIN_EMAIL": "admin@homelab.test",
            "CREDENTIALS_DIRECTORY": str(root / "creds"),
            "STATE_DIRECTORY": str(root / "state"),
            "GITEA_COMMAND": gitea,
            "GITEA_CUSTOM": str(root / "custom"),
            "GITEA_WORK_DIR": str(root),
            "GITEA_OWNER": "homelab",
            "GITEA_REPOSITORY": "home-manager",
        }
        script = Path(bootstrap.__file__)
        with (root / "gitea.log").open("w+") as log:
            child = subprocess.Popen([gitea, "web"], cwd=root, env=env, stdout=log, stderr=log)
            try:
                for _ in range(2):
                    subprocess.run([sys.executable, str(script), "gitea"], env=env, check=True, timeout=125)
                assert not (root / "state" / "pending-password").exists()
                assert not (root / "ssh" / "authorized_keys").exists()

                os.environ["APP_URL"] = env["APP_URL"]
                auth = (env["GITEA_OWNER"], password)
                repo = "/api/v1/repos/homelab/home-manager"
                _, protection = bootstrap.request("GET", f"{repo}/branch_protections/main", auth=auth)
                assert protection["push_whitelist_usernames"] == ["homelab"]
                assert not protection["enable_force_push"]
                _, details = bootstrap.request("GET", repo, auth=auth)
                assert details["private"] and details["has_actions"]
                assert not details["has_pull_requests"]
                _, registration = bootstrap.request(
                    "POST", f"{repo}/actions/runners/registration-token", auth=auth,
                )
                assert registration["token"]
            except (AssertionError, OSError, RuntimeError, subprocess.SubprocessError):
                log.seek(0)
                print(log.read(), file=sys.stderr)
                raise
            finally:
                child.terminate()
                child.wait(timeout=10)


if __name__ == "__main__":
    test_gitea()
