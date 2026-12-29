#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
: "${VAULT_TOKEN:?Provide a local Vault token with pki/sign/vault access}"
dir="$HOME/.config/homelab/vault-tls"
mkdir -p -m 700 "$dir"
tmp=$(mktemp -d "$dir/.issue.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
terraform output -raw root_ca > "$tmp/ca.pem"
if [[ -s "$dir/ca.pem" ]]; then
  cmp "$tmp/ca.pem" "$dir/ca.pem"
  export CURL_CA_BUNDLE="$dir/ca.pem"
  addr=https://127.0.0.1:8200
else
  addr=http://127.0.0.1:8200
fi
network=$(terraform -chdir=../../../docker/homelab output -json network_config)
host="vault.$(jq -r .domain <<< "$network")"
ips=$(jq -r '["127.0.0.1", .service_ips.vault.kind] | join(",")' <<< "$network")
openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$host" \
  -addext "subjectAltName=DNS:$host,DNS:localhost,IP:${ips//,/,IP:}" \
  -keyout "$tmp/key.pem" -out "$tmp/server.csr" 2>"$tmp/openssl.log"
jq -n --rawfile csr "$tmp/server.csr" --arg host "$host" --arg ips "$ips" \
  '{csr:$csr,common_name:$host,alt_names:"localhost",ip_sans:$ips,ttl:"2160h"}' > "$tmp/request"
printf 'X-Vault-Token: %s\n' "$VAULT_TOKEN" |
  curl -fsS -H @- --json "@$tmp/request" "$addr/v1/pki/sign/vault" > "$tmp/result"
jq -er '.data.certificate, .data.issuing_ca' "$tmp/result" > "$tmp/fullchain.pem"
openssl verify -CAfile "$tmp/ca.pem" -untrusted "$tmp/fullchain.pem" \
  -verify_hostname "$host" "$tmp/fullchain.pem"
openssl x509 -in "$tmp/fullchain.pem" -noout -checkip 127.0.0.1 -enddate
# The private host parent protects files mounted for the container's vault UID.
mkdir -p "$dir/server"
chmod 755 "$dir/server"
if [[ ! -s "$dir/ca.pem" ]]; then install -m 0444 "$tmp/ca.pem" "$dir/ca.pem"; fi
install -m 0444 "$tmp/key.pem" "$dir/server/key.pem"
install -m 0444 "$tmp/fullchain.pem" "$dir/server/fullchain.pem"
if [[ $addr == https:* ]]; then docker kill --signal HUP vault >/dev/null; fi
