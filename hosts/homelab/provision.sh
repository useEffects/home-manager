#!/usr/bin/env bash
# Creates the homelab server in the current Azure subscription from the last
# commit. Azure offers no NixOS image, so a temporary Ubuntu machine installs
# NixOS on the disk that the server then boots from. SSH is never open to the
# internet, not even during the installation.
set -euo pipefail
cd "$(dirname "$0")/../.."

export AZURE_DEFAULTS_GROUP=homelab-rg
export AZURE_DEFAULTS_LOCATION=centralindia
export AZURE_CORE_OUTPUT=none
size=Standard_B4als_v2
dns_name=homelab-aprilia # address.nix has the full names

run_on() {
  az vm run-command invoke --name "$1" --command-id RunShellScript \
    --scripts "$2" --query 'value[0].message' --output tsv
}

if [ "$(az group exists --name homelab-rg --output tsv)" = true ]; then
  echo 'homelab-rg already exists, and installing again would erase its disk.'
  exit 1
fi

echo 'Choose the password for sudo and the Azure serial console.'
password_hash=$(openssl passwd -6)
source=$(git archive HEAD flake.nix flake.lock users hosts/homelab | gzip | base64 -w0)

echo 'Creating the network and disk...'
az group create --name homelab-rg
az network nsg create --name homelab-nsg
az network nsg rule create --nsg-name homelab-nsg --name tailscale \
  --priority 100 --protocol Udp --destination-port-ranges 41641 3478
az network nsg rule create --nsg-name homelab-nsg --name headscale \
  --priority 110 --protocol Tcp --destination-port-ranges 443
# Nothing listens on these ports. They let scanners reach the server, which then
# bans them. Ports 22 and 80 stay out, because the owner's own devices may try
# them before they are in the tailnet.
az network nsg rule create --nsg-name homelab-nsg --name bait \
  --priority 120 --protocol Tcp --destination-port-ranges \
  21 23 445 1433 3306 3389 5432 5900 6379 8080 27017
az network vnet create --name homelab-vnet --subnet-name default
az network public-ip create --name homelab-ip --sku Standard \
  --dns-name "$dns_name"
az network nic create --name homelab-nic --vnet-name homelab-vnet \
  --subnet default --network-security-group homelab-nsg \
  --public-ip-address homelab-ip
# The address can only have one name of its own. Traffic Manager adds the second,
# without health checks, since the apps aren't reachable from the internet.
az network traffic-manager profile create --name homelab-apps \
  --routing-method Priority --unique-dns-name "$dns_name"
az network traffic-manager endpoint create --profile-name homelab-apps \
  --name homelab --type azureEndpoints --always-serve Enabled \
  --target-resource-id "$(
    az network public-ip show --name homelab-ip --query id --output tsv
  )"
az disk create --name homelab-disk --size-gb 128 --sku Premium_LRS \
  --os-type Linux --hyper-v-generation V2

echo 'Installing NixOS (about 5 minutes)...'
az vm create --name installer --image Ubuntu2404 --size "$size" \
  --nics homelab-nic --attach-data-disks homelab-disk \
  --os-disk-delete-option Delete \
  --admin-username installer --ssh-key-values ~/.ssh/homelab.pub
install=$(
  cat <<'EOF'
set -euo pipefail
export HOME=/root NIX_CONFIG='experimental-features = nix-command flakes'
disk=/dev/disk/azure/scsi1/lun0
sfdisk "$disk" <<< 'label: gpt
size=1GiB, type=uefi
type=linux'
udevadm settle
mkfs.vfat -n ESP "$disk-part1"
mkfs.ext4 -q -L nixos "$disk-part2"
mount "$disk-part2" /mnt
mount --mkdir -o umask=0077 "$disk-part1" /mnt/boot

curl -fsSL https://nixos.org/nix/install | sh -s -- --daemon --yes
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
mkdir /root/homelab
base64 -d <<< "$source" | tar -xz -C /root/homelab
with_tools() {
  nix shell --inputs-from path:/root/homelab \
    nixpkgs-system#nixos-install-tools -c "$@"
}
with_tools nixos-install --flake path:/root/homelab#homelab \
  --no-root-passwd --no-channel-copy
with_tools nixos-enter --root /mnt \
  -c "echo 'aprilia:$password_hash' | /run/current-system/sw/bin/chpasswd -e"
umount -R /mnt
echo NixOS is installed
EOF
)
result=$(run_on installer "#!/bin/bash
source='$source'
password_hash='$password_hash'
$install")
grep -qx 'NixOS is installed' <<< "$result" || {
  echo "$result"
  exit 1
}

echo 'Starting the server...'
az vm delete --name installer --yes
az vm create --name homelab --size "$size" --nics homelab-nic \
  --attach-os-disk homelab-disk --os-type linux
az vm boot-diagnostics enable --name homelab

echo 'Waiting for the certificates and for the server to join its tailnet...'
result=$(run_on homelab 'PATH=/run/current-system/sw/bin
timeout 10m sh -c "until systemctl is-active join-tailnet; do sleep 5; done" &&
  headscale preauthkeys create --user 1')
key=$(grep -o 'hskey-auth-[^ ]*' <<< "$result") || {
  echo "$result"
  exit 1
}
echo "Done. Add your first device within an hour:
sudo tailscale up --auth-key $key \\
  --login-server https://$dns_name.$AZURE_DEFAULTS_LOCATION.cloudapp.azure.com"
