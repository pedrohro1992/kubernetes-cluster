#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash lab.sh ssh 'bash -se' <<'REMOTE'
umask 077
mountpoint -q /data
sudo install -d -o ubuntu -g ubuntu -m 700 /data/homelab
mkdir -p /data/homelab/{source,config,states/runner/{shared,smoke},states/vault-bootstrap} ~/.config ~/.local/share/homelab
for pair in "config:$HOME/.config/homelab" "states:$HOME/.local/share/homelab/states"; do
  dest=${pair#*:}
  src=/data/homelab/${pair%%:*}
  if [[ ! -e $dest ]]; then ln -sT "$src" "$dest"; fi
  [[ $(realpath "$dest") == "$src" ]] || exit 1
done
REMOTE
bash lab.sh sync
bash lab.sh ssh 'bash -se' <<'REMOTE'
umask 077
cd /data/homelab/source/infrastructure/docker/homelab
if [[ ! -f terraform.tfvars ]]; then
  printf 'kind_network_external = false\nrunner_location = "aws"\nvault_memory_mib = 1024\n' >terraform.tfvars
fi
bash scripts/init-state.sh
if [[ ! -s ~/.local/share/homelab/states/docker/terraform.tfstate ]]; then
  for name in mysql powerdns powerdns-admin; do bash "scripts/init-$name.sh"; done
fi
cd ../../shared-services/homelab/bootstrap
terraform init -lockfile=readonly -backend-config="path=$HOME/.local/share/homelab/states/vault-bootstrap/terraform.tfstate"
REMOTE
