#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$HOME/.local/share/homelab/states"
mkdir -p "$root/docker" "$root/runner"
target="$root/docker/terraform.tfstate"
if [[ -s terraform.tfstate ]]; then
  if [[ -s "$target" ]]; then
    echo "Both state files exist. Reconcile them manually." >&2
    exit 1
  fi
  backup="$target.before-migration-$(date +%s)"
  cp terraform.tfstate "$backup"
fi
terraform init -migrate-state -backend-config="path=$target"
if [[ -n ${backup:-} && -s terraform.tfstate ]]; then
  # Migration may leave a stale source state. Archive it only after comparing resources.
  diff <(jq -S '{lineage,resources,outputs}' "$backup") <(jq -S '{lineage,resources,outputs}' "$target") >/dev/null
  mv terraform.tfstate "$backup.original"
fi
