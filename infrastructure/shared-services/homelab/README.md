# Shared services

The local `bootstrap` root owns both CA mounts, the issuing roles, KV v2 and
GitHub JWT authentication. The parent root manages only authoritative DNS.
Keep their states separate; never grant a runner access to the bootstrap state.

## Initial trust setup (WSL host)

Start the Docker root with `-var=vault_tls_enabled=false` only on a fresh
installation. Initialize and unseal Vault before proceeding. Review the
repository ID, owner ID, workflow and branch in `bootstrap/github.tf` first.
Use the same domain and static addresses as the Docker environment.

From this directory, in a shell with local administrative Vault access:

```bash
umask 077
states="$HOME/.local/share/homelab/states"
mkdir -p "$states/vault-bootstrap" "$states/runner/shared"
export VAULT_ADDR=http://127.0.0.1:8200
read -rsp 'Local Vault token: ' VAULT_TOKEN
export VAULT_TOKEN
terraform -chdir=bootstrap init -backend-config="path=$states/vault-bootstrap/terraform.tfstate"
terraform -chdir=bootstrap apply
bash bootstrap/issue-vault-tls.sh
terraform -chdir=../../docker/homelab apply
```

The last command enables TLS and replaces the Vault container. Unseal with
two distinct shares using `docker exec -it vault vault operator unseal`.
Then configure the local CLI and seed the existing PowerDNS API key:

```bash
export VAULT_ADDR=https://127.0.0.1:8200
export VAULT_CACERT="$HOME/.config/homelab/vault-tls/ca.pem"
bash bootstrap/sync-dns-key.sh
unset VAULT_TOKEN
```

Repeat the sync after PowerDNS key rotation. The runner can read this single
KV entry; the key itself has administrative access to the PowerDNS API.
Only the public root certificate is mounted in the runner. Protect the Vault
volume and the unseal shares separately: Terraform cannot recover CA keys.

## Certificates

The root signs only the intermediate. The `pki/sign/vault` role signs a
locally generated CSR for 90 days. Before expiry, run
`bash bootstrap/issue-vault-tls.sh` with a token allowed to sign that role.
The script verifies the chain, replaces the leaf files and reloads Vault
with SIGHUP. Check the live certificate with:

```bash
openssl s_client -connect 127.0.0.1:8200 -CAfile "$VAULT_CACERT" \
  -verify_ip 127.0.0.1 -verify_return_error </dev/null | openssl x509 -noout -dates
```

## DNS deployments

Pin a reviewed public commit in the private deployment repository. Its
manual `shared` workflow obtains a short-lived Vault token with GitHub OIDC,
reads the DNS key, and keeps the saved plan under `$states/runner/shared`.
Review the plan and verify its digest before dispatching apply. The initial
records are `dns` and `vault`; set `gateway_ipv4` only after the Kubernetes
Gateway is reachable. The planning and apply jobs use the same external
state file and never need the Docker socket.
