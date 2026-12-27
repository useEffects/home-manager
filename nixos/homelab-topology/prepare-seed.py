import argparse
import io
import ipaddress
import json
import os
from pathlib import Path
import subprocess
import tarfile


def capture(*args, input=None):
    return subprocess.run(
        args, check=True, input=input, text=True, stdout=subprocess.PIPE
    ).stdout.strip()


def wg_keypair():
    private = capture("wg", "genkey")
    return private, capture("wg", "pubkey", input=private + "\n")


def interface(private_key, link):
    lines = [
        "[Interface]",
        f"Address = {', '.join(link['address'])}",
        f"PrivateKey = {private_key}",
        f"MTU = {link['mtu']}",
    ]
    if link.get("listenPort") is not None:
        lines.append(f"ListenPort = {link['listenPort']}")
    for peer in link["peers"]:
        lines += [
            "",
            "[Peer]",
            f"PublicKey = {peer['publicKey']}",
            f"AllowedIPs = {', '.join(peer['allowedIPs'])}",
        ]
        if peer.get("endpoint") is not None:
            lines.append(f"Endpoint = {peer['endpoint']}")
        if peer.get("persistentKeepalive") is not None:
            lines.append(f"PersistentKeepalive = {peer['persistentKeepalive']}")
    return "\n".join(lines) + "\n"


def archive_member(archive, name, mode, data=None):
    info = tarfile.TarInfo(name)
    info.mode = mode
    if data is None:
        info.type = tarfile.DIRTYPE
        archive.addfile(info)
    else:
        info.size = len(data)
        archive.addfile(info, io.BytesIO(data))


def seed(archive_path, username, operator_key, tunnels, host_key):
    with tarfile.open(archive_path, "w") as archive:
        base = "var/lib"
        secrets = f"{base}/homelab-secrets"
        authorized = f"{base}/homelab-bootstrap/{username}"
        for path, mode in [
            (secrets, 0o700),
            (f"{secrets}/bootstrap", 0o700),
            (f"{base}/homelab-bootstrap", 0o755),
            (authorized, 0o755),
        ]:
            archive_member(archive, path, mode)
        for name, text in tunnels.items():
            archive_member(archive, f"{secrets}/bootstrap/{name}.conf", 0o600, text.encode())
        archive_member(archive, f"{authorized}/authorized_keys", 0o644, operator_key)
        for suffix, mode in [("", 0o600), (".pub", 0o644)]:
            archive_member(
                archive,
                f"etc/ssh/ssh_host_ed25519_key{suffix}",
                mode,
                Path(str(host_key) + suffix).read_bytes(),
            )


def client(private_key, public_key, source, destination, address, port, forwards, mtu):
    wg = interface(
        private_key,
        {
            "address": [f"{source}/32"],
            "mtu": mtu,
            "peers": [
                {
                    "publicKey": public_key,
                    "allowedIPs": destination,
                    "endpoint": f"{address}:{port}",
                    "persistentKeepalive": 25,
                }
            ],
        },
    )
    return wg + "".join(
        f"\n[TCPClientTunnel]\nBindAddress = 127.0.0.1:{bind}\nTarget = {target}\n"
        for bind, target in forwards
    )


def main():
    parser = argparse.ArgumentParser(description="Prepare private seed bundles for an Azure rehearsal")
    parser.add_argument("layout", type=Path)
    parser.add_argument("public_ipv4", type=ipaddress.IPv4Address)
    parser.add_argument("output", type=Path, help="New private directory outside Git and the Nix store")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.is_relative_to("/nix/store"):
        parser.error("Seed bundles must not be written to the Nix store")
    os.umask(0o077)
    output.mkdir(mode=0o700)

    definition = json.loads(args.layout.read_text())
    layout = definition["layout"]
    wireguard = layout["wireguard"]
    accounts = definition["accounts"]
    roles = {
        "juniper": (22251, {"wg-app": "juniperApp", "wg-edge-admin": "juniperAdmin"}),
        "mayzee": (22252, {"wg-app": "mayzeeApp", "wg-admin": "mayzeeAdmin"}),
        "aprilia": (22253, {"wg-app": "apriliaApp", "wg-admin": "apriliaAdmin"}),
    }
    private = {}
    public = {}
    names = ["operator"] + [name for _, keys in roles.values() for name in keys.values()]
    for name in names:
        private[name], public[name] = wg_keypair()

    operator_key = output / "operator"
    capture("ssh-keygen", "-q", "-N", "", "-t", "ed25519", "-f", str(operator_key))
    operator_public = (output / "operator.pub").read_bytes()

    known_hosts = []
    ssh_config = []
    for role, (ssh_port, keys) in roles.items():
        username = accounts[role]
        host_key = output / f"{role}-host"
        capture("ssh-keygen", "-q", "-N", "", "-t", "ed25519", "-f", str(host_key))
        host_public = (output / f"{role}-host.pub").read_text().split()[:2]
        known_hosts.append(f"{role} {' '.join(host_public)}\n")
        ssh_config.append(
            f"Host {role}\n  HostName 127.0.0.1\n  Port {ssh_port}\n  User {username}\n"
            f"  HostKeyAlias {role}\n  IdentityFile \"{operator_key}\"\n"
            f"  UserKnownHostsFile \"{output / 'known_hosts'}\"\n"
            "  IdentitiesOnly yes\n  StrictHostKeyChecking yes\n"
        )
        tunnels = definition["tunnels"][role]
        for link in tunnels.values():
            for peer in link["peers"]:
                peer["publicKey"] = public[peer["publicKey"]]
        seed(
            output / f"{role}.tar",
            username,
            operator_public,
            {name: interface(private[keys[name]], link) for name, link in tunnels.items()},
            host_key,
        )
        host_key.unlink()

    (output / "known_hosts").write_text("".join(known_hosts))
    (output / "ssh_config").write_text("".join(ssh_config))
    (output / "edge.conf").write_text(
        client(
            private["operator"], public["juniperAdmin"], wireguard["edgeClient"],
            [f"{wireguard['edgeAdmin']}/32"], args.public_ipv4, wireguard["edgeAdminPort"],
            [(22251, f"{wireguard['edgeAdmin']}:22"), (18443, f"{wireguard['edgeAdmin']}:443")], 1380,
        )
    )
    (output / "home.conf").write_text(
        client(
            private["operator"], public["mayzeeAdmin"], wireguard["homeClient"],
            [f"{wireguard['homeAdmin']}/32", f"{wireguard['desktopAdmin']}/32", layout["azure"]["homeCidr"]],
            args.public_ipv4, wireguard["homeAdminPort"],
            [
                (22252, f"{wireguard['homeAdmin']}:22"),
                (22253, f"{wireguard['desktopAdmin']}:22"),
                (19090, f"{layout['azure']['aprilia']}:{layout['services']['immichMl']}"),
            ],
            1280,
        )
    )


if __name__ == "__main__":
    main()
