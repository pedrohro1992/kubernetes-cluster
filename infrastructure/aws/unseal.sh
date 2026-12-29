#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Submit distinct shares over authenticated SSH, never through arguments.
status=$(bash lab.sh ssh 'docker exec vault vault status -format=json || test $? = 2')
jq -e '.initialized' <<<"$status" >/dev/null
if jq -e '.sealed' <<<"$status" >/dev/null; then
  for index in 0 1; do
    if [[ -n ${1:-} ]]; then
      jq -erj ".unseal_keys_b64[$index]" "$1"
    else
      read -rsp "Unseal share $((index + 1)): " share
      printf '%s' "$share"
      unset share
    fi | bash lab.sh ssh 'docker exec -i vault vault write sys/unseal key=- >/dev/null'
  done
fi
bash lab.sh ssh 'docker exec vault vault status'
