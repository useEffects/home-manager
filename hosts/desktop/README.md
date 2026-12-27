# Aprilia homelab workloads

`nixosModules.desktop` includes Aprilia's workload options, disabled until
you enable them in the machine's own NixOS system. This workload module does
not set disks, addresses on an interface, or GPU acceleration. It runs the
pinned CPU Immich ML package without the Immich server, database, or media.

```nix
{
  services.aprilia = {
    enable = true;
    giteaUrl = "https://gitea.example.com/";
  };
}
```

Set `giteaUrl` to Juniper's HTTPS Gitea base URL. The lab defaults are
`apriliaAddress = "10.76.0.5"`, `mayzeeAddress = "10.76.0.4"`,
`machineLearningPort = 3003`, and `leasePort = 8090`. Set matching private
addresses and ports on Mayzee. Only Mayzee can reach the ML listener, including
when the host trusts other local interfaces. The first inference may download
models into the service's private cache.

Use a private Gitea repository (`homelab/home-manager` in the lab) with Actions
enabled and `main` protected. Do not allow untrusted writers, forks or
unreviewed workflow execution in this repository: host-mode runners can execute
code as their service users, and a workflow's own branch guard cannot secure
other workflows. Register both runners with the **repository** registration
token, not an instance or organization token. Supply the three files below as
root-readable runtime credentials, not Nix path literals or Git files:

| `services.aprilia` option | Default path | Raw content |
| --- | --- | --- |
| `nixRunnerTokenFile` | `/var/lib/homelab-secrets/aprilia-nix-runner-token` | Repository runner registration token |
| `mlRunnerTokenFile` | `/var/lib/homelab-secrets/aprilia-ml-runner-token` | Repository runner registration token |
| `leaseTokenFile` | `/var/lib/homelab-secrets/immich-lease-token` | Same narrow bearer token as Mayzee |

`nixos-build.yml` runs on protected `main` pushes or manual dispatch. The
`aprilia-nix` runner builds the three host closures without activating them.
It uses the same `/nix/store` as the host, uses neither a cache service nor a
trusted Nix user, and verifies a new store output is visible and reusable with
substitution and local building disabled.

Dispatch `immich-ml.yml` on protected `main` to drain Mayzee's batch. The
`aprilia-immich-ml` runner renews the lease while work is pending and releases
it when the queues are empty. Mayzee re-pauses on release or expiry, including
after a power loss. When Aprilia is off, jobs can wait for the runner and assets
stay on Mayzee; work remaining after a drain timeout stays queued. The ML job
does not receive the Immich API key or backup credentials.

Gatus can read each workflow's status and conclusion from
`/api/v1/repos/homelab/home-manager/actions/workflows/{workflow_id}/runs`
with repo Actions read access. Treat a queued run as waiting, not a failure.
