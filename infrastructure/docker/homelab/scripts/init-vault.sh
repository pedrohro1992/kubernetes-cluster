#!/usr/bin/env bash
set -euo pipefail
umask 077

# Run on the Docker host using the same daemon as Terraform.
command -v jq >/dev/null
if docker exec vault vault operator init -status >/dev/null; then
  echo "Vault is already initialized. Use vault operator unseal to unlock it."
  exit 0
else
  status=$?
  [[ $status == 2 ]] || exit "$status"
fi

dir=$(mktemp -d "$HOME/.homelab-vault.XXXXXXXX")
file="$dir/init.json"
echo "Recovery file: $file"
docker exec vault vault operator init -key-shares=3 -key-threshold=2 -format=json > "$file"
echo "Store the keys and token separately in secure locations before removing the file."

for index in 0 1; do
  jq -erj ".unseal_keys_b64[$index]" "$file" |
    docker exec -i vault vault write sys/unseal key=- >/dev/null
done
docker exec vault vault status
