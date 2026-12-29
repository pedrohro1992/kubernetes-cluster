#!/usr/bin/env bash
set -euo pipefail
: "${VAULT_TOKEN:?Provide a local Vault token with homelab/data/powerdns write access}"
file=${1:-"$HOME/.config/homelab/powerdns/api-key"}
test -s "$file"
export CURL_CA_BUNDLE="$HOME/.config/homelab/vault-tls/ca.pem"
printf 'X-Vault-Token: %s\n' "$VAULT_TOKEN" |
  curl -fsS -H @- --json @<(jq -n --rawfile key "$file" '{data:{api_key:$key}}') \
  https://127.0.0.1:8200/v1/homelab/data/powerdns >/dev/null
