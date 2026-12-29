#!/usr/bin/env bash
set -euo pipefail
umask 077

dir=${1:-"$HOME/.config/homelab/pdns-mysql"}
command -v openssl >/dev/null
mkdir -p -m 700 "$dir"
if [[ -L "$dir" || ! -O "$dir" || $(stat -c %a "$dir") != 700 ]]; then
  echo "Use a private directory owned by the current user (mode 0700)." >&2
  exit 1
fi

# Never replace a password after MySQL has initialized its data directory.
if [[ -s "$dir/root-password" && -s "$dir/user-password" ]]; then
  echo "Using existing MySQL credentials in $dir"
  exit 0
fi
if [[ -e "$dir/root-password" || -e "$dir/user-password" ]]; then
  echo "Incomplete credentials in $dir. Restore both password files before continuing." >&2
  exit 1
fi

set -C
for file in root-password user-password; do
  openssl rand -hex 32 > "$dir/$file"
  # The mysql UID needs read access to individual mounts; the host directory stays private.
  chmod 0444 "$dir/$file"
done
echo "Created MySQL credentials in $dir"
