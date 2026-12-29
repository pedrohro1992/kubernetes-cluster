#!/usr/bin/env bash
set -euo pipefail
umask 077

dir=${1:-"$HOME/.config/homelab/powerdns-admin"}
mkdir -p -m 700 "$dir"
if [[ -L "$dir" || ! -O "$dir" || $(stat -c %a "$dir") != 700 ]]; then
  echo "Use a private directory owned by the current user (mode 0700)." >&2
  exit 1
fi
if [[ -s "$dir/secret-key" && -s "$dir/salt" ]]; then
  echo "Using existing PowerDNS Admin secrets in $dir"
  exit 0
fi
if [[ -e "$dir/secret-key" || -e "$dir/salt" ]]; then
  echo "Incomplete secret files. Restore the original key and salt." >&2
  exit 1
fi
set -C
salt=$(python3 -c 'import bcrypt; print(bcrypt.gensalt().decode())')
openssl rand -hex 32 > "$dir/secret-key"
printf '%s\n' "$salt" > "$dir/salt"
