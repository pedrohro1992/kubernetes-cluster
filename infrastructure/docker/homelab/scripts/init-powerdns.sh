#!/usr/bin/env bash
set -euo pipefail
umask 077

file=${1:-"$HOME/.config/homelab/powerdns/api-key"}
dir=$(dirname "$file")
mkdir -p -m 700 "$dir"
if [[ -L "$dir" || ! -O "$dir" || $(stat -c %a "$dir") != 700 ]]; then
  echo "Use a private directory owned by the current user (mode 0700)." >&2
  exit 1
fi
if [[ -s "$file" ]]; then
  # PowerDNS Admin uses the file verbatim as an HTTP header value.
  if [[ $(wc -l < "$file") -gt 0 ]]; then
    echo "The API key must be a single value without a trailing newline." >&2
    exit 1
  fi
  echo "Using the existing API key in $file"
  exit 0
fi

set -C
key=$(openssl rand -hex 32)
printf '%s' "$key" > "$file"
# Only the file is mounted inside the container. Its parent stays private.
chmod 0444 "$file"
