#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
dir="$HOME/.config/homelab/aws"
mkdir -p "$dir" "$HOME/.ssh"
if [[ ${1:-} == init ]]; then
  if [[ ! -e ~/.ssh/homelab-aws ]]; then
    ssh-keygen -t ed25519 -C homelab -f ~/.ssh/homelab-aws
  fi
  if [[ ! -e $dir/windows.key ]]; then
    wg genkey >"$dir/windows.key"
  fi
  wg pubkey <"$dir/windows.key" >"$dir/windows.pub"
  exit
fi
instance=$(terraform -chdir=vpn output -raw instance_id)
endpoint=$(terraform -chdir=vpn output -raw endpoint)
console=$(aws ec2 get-console-output --region us-east-1 --instance-id "$instance" \
  --latest --query Output --output text)
server=$(sed -n 's/.*HOMELAB_WG_PUBLIC=\([A-Za-z0-9+/]*=\).*/\1/p' <<<"$console" | tail -1)
[[ $server =~ ^[A-Za-z0-9+/]{43}=$ ]] || {
  echo "No server key in EC2 console output. Check cloud-init." >&2
  exit 1
}
host=$(awk '/^ssh-ed25519 / {print $2}' <<<"$console" | tail -1)
if [[ $host =~ ^[A-Za-z0-9+/]+={0,2}$ ]]; then
  printf '10.215.24.1 ssh-ed25519 %s\n' "$host" >"$dir/gateway_hosts"
  ssh-keygen -lf "$dir/gateway_hosts"
fi
tmp=$(mktemp "$dir/.profile.XXXXXXXX")
cat >"$tmp" <<EOF
[Interface]
PrivateKey = $(cat "$dir/windows.key")
Address = 10.215.24.2/32
MTU = 1380

[Peer]
PublicKey = $server
Endpoint = $endpoint:51820
AllowedIPs = 10.215.24.1/32, 10.0.201.10/32
PersistentKeepalive = 25
EOF
mv "$tmp" "$dir/homelab.conf"
echo "Import $dir/homelab.conf into WireGuard."
