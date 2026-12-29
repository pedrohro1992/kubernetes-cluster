# Homelab Docker infrastructure

Run the following commands from this directory with Terraform >= 1.14.4:

```sh
bash scripts/init-state.sh
terraform fmt -check
terraform validate
bash scripts/init-mysql.sh
bash scripts/init-powerdns.sh
bash scripts/init-powerdns-admin.sh
terraform plan
```

Defaults are defined in `variables.tf`. To override them, copy
`terraform.tfvars.example` to `terraform.tfvars` and edit the copy.
Commit `.terraform.lock.hcl` to keep provider versions reproducible.

## Shared networks

Before the first `apply`, check `docker network ls` and the host routing table.

- Existing `kind` network (default): the module checks the bridge's IPv4
  subnet and gateway. Keep the existing IPv6 configuration. If needed, set
  `network_cidrs.kind` to match `docker network inspect kind`.
- Fresh host without `kind`: set `kind_network_external = false` in
  `terraform.tfvars` before the first `apply` and keep that value. Terraform
  creates the IPv4 bridge that Kind will use for the cluster.
- `infra`: managed by this environment. If it already exists, check that its
  configuration matches and import it before applying:
  `terraform import 'module.network["infra"].docker_network.this[0]' NETWORK_ID`.

On a fresh host, start with `terraform apply -var=vault_tls_enabled=false`
until the first certificate is issued. Then follow the
[shared services bootstrap](../../shared-services/homelab/README.md).
For an existing TLS deployment, review the plan, run `terraform apply`
and inspect `terraform output network_config`.
Managed networks use `prevent_destroy` and allocate dynamic IPs from the last
quarter of the subnet (`172.19.192.0/18` for the default `infra` network).
The Kubernetes state does not manage these networks.

Containers receive their IPs and aliases from `network_config` when they
join a network. The module cannot reserve addresses on an external `kind`
network. Check that static IPs are free before starting services.

## Conventions

- Use `kind` and `infra` for services and `ci` for the private runner.
- Use lowercase, hyphenated service names such as `pdns-server-mysql`.
- Place bind mounts under `<storage_root>/<service>/` on the Docker host.
- Set explicit memory and CPU limits for every container to bound WSL usage.
- Run each environment from its own directory. Always initialize this root
  with `bash scripts/init-state.sh` (requires `jq`). The script backs up and
  migrates an existing default-workspace state to
  `~/.local/share/homelab/states/docker/terraform.tfstate`. Back up this
  directory separately. Do not initialize a second local state in a fresh checkout.

## Private GitHub Actions runner

Set `runner_repository` to your **private** deployment repository and
`runner_host_uid` to `id -u` (default 1000). The image targets Linux amd64.
After `terraform apply`, run `bash scripts/register-github-runner.sh` with
an authenticated GitHub CLI. The CLI obtains a short-lived registration
token and passes it through stdin. Use `--prompt` to enter one manually.
No personal token or Docker socket is mounted. The container waits for
registration on first boot. Check GitHub's runner page for connectivity.

Only trusted jobs should run here. The runner persists its identity in
`github-runner-registration` and deletes the repository checkout after jobs.
It mounts only `~/.local/share/homelab/states/runner` at `/states`, never the
Docker bootstrap state. Keep the repository private and limit write access.
The dedicated `ci` network also connects the runner to the Vault HTTPS
listener and the PowerDNS API. The runner receives the public CA certificate,
not the Vault server key. It has no direct attachment to `kind` or `infra`.

Run `bash scripts/remove-github-runner.sh` while idle before changing the
repository or retiring the runner. Automatic updates are disabled: review
runner releases weekly and update the pinned image version and digest in
`modules/docker/github-runner/image/Dockerfile` and the local tag in `main.tf`.
Rebuild with Terraform within GitHub's 30-day update window, sooner for
critical releases. The registration volume survives container replacement.

### Test the private workflow

In `homelab-deployments`, run **Runner healthcheck** and then **Terraform**
with `target=smoke` and `operation=plan`. Check the plan locally:

```sh
cd ~/.local/share/homelab/states/runner/smoke
cat review.txt
sha256sum review.tfplan
```

Match the digest against the Actions log. To apply the reviewed plan, run
**Terraform** with `operation=apply`, `target=smoke`, and that digest as
`plan_sha256`. This only records the pinned public commit SHA in a test state.
The public validation workflow runs on `ubuntu-latest` without local access.

If a runner is killed abruptly, GitHub may retain its previous session briefly.
Wait for `Listening for Jobs` in `docker logs github-runner` before dispatching
a new job. Do not register a second runner to resolve a session conflict.

## Bootstrap credentials

Keep bootstrap secrets outside the repository in files with restrictive
permissions. When a service accepts a secret file, mount it read-only and
pass only its path to Terraform. Avoid reading its contents with `file()`.

Keep Vault unseal keys and the initial root token outside Terraform.
Protect state files and saved plans: `sensitive` hides values from terminal
output but does not prevent Terraform from storing them in these files.

## PowerDNS MySQL

Run `bash scripts/init-mysql.sh` on the Docker host before the first apply.
It requires OpenSSL and creates `root-password` and `user-password` under
`~/.config/homelab/pdns-mysql`. For a custom location, set `mysql_secrets_dir`
and pass the same absolute path to the script. On WSL, use the Linux filesystem
so directory permissions are enforced.

The private directory (0700) protects the files on the host. Each file is
mounted read-only so the container's MySQL user can read it. Back up both
files securely with the database. MySQL uses them to create accounts only
when `pdns-mysql-volume` is empty. To rotate credentials, update the MySQL
accounts and the corresponding files together. Never regenerate missing
credentials for an existing database.

The `powerdns` database is available at `pdns-server-mysql:3306` on `infra`
only, with no published port. The dedicated account is `powerdns-svc-user`;
root is local to the container. The health check runs an authenticated query
over TCP. Run `terraform output powerdns_mysql` for connection details.
The PowerDNS module installs the schema before starting the DNS server.

The container has a 512 MiB memory limit, 128 MiB soft reservation, no swap
and a 0.5 CPU limit. The configuration caps connections at 30 and disables
Performance Schema and the X Plugin to reduce memory usage.

## PowerDNS Authoritative

Run `bash scripts/init-powerdns.sh` before applying. For a custom key path,
pass the same absolute path to the script and `powerdns_api_key_file`.
The default key is `~/.config/homelab/powerdns/api-key`. Keep its directory
private (0700). The API key file must not contain a trailing newline. After
rotating it, recreate both containers to refresh their bind mounts. PowerDNS
reads the key and the MySQL service password from
read-only mounts and renders its private configuration in memory on startup.

Schema initialization uses the Docker CLI, Bash and the SQL file bundled with
the pinned PowerDNS image. It imports only into an empty database and checks
for the seven expected tables. Review migrations separately when upgrading.

Run `terraform output powerdns` to inspect the addresses. The authoritative
server listens on TCP and UDP port 53 on both Docker networks. Host queries
use `127.0.0.1:1053` by default to avoid WSL port 53 interception. Override
`powerdns_host_port` to change the published port. This is not a recursive
resolver: queries outside configured zones can return `REFUSED`.

The API at `http://127.0.0.1:8081/api/v1/servers/localhost` requires the
`X-API-Key` header. Its source ACL allows loopback, the Docker gateways,
PowerDNS Admin on `infra` and the runner on `ci`.
Docker DNS aliases do not create authoritative zones.

## PowerDNS Admin

Run `bash scripts/init-powerdns-admin.sh` before the first apply. It needs
OpenSSL and Python 3 with `bcrypt`. Keep the signing key and salt in
`~/.config/homelab/powerdns-admin` and back them up with `pda-data`, the
SQLite volume for accounts and settings. DNS zones remain in MySQL.
If you override `powerdns_admin_secrets_dir`, pass the same absolute path
as the first argument to both Admin scripts.

After the first apply, run `bash scripts/create-powerdns-admin.sh` on the
Docker host. Sign in at `http://127.0.0.1:9191` as `admin` with the password
from `~/.config/homelab/powerdns-admin/initial-password`. Change the password,
update the placeholder email, and remove the initial password file.
The script cannot reset existing accounts. Public registration is disabled.

The container connects to `http://pdns-server:8081` on `infra` using the
existing read-only API key file. One Gunicorn worker shares a 256 MiB RAM
limit and 0.25 CPU with the application. The memory reservation is 64 MiB.

## Vault

Vault uses the `file` backend at `/vault/file` on `vault-data-volume`,
protected by `prevent_destroy`. The health check tests API responsiveness
even while Vault is sealed. Run `terraform output vault` for the endpoints.
Vault has a 512 MiB RAM limit, a 128 MiB soft reservation, no swap, and a
0.5 CPU limit.

After the first `apply`, run this on the Docker host with `jq` installed
and the Docker CLI connected to the same daemon as Terraform:

```sh
bash scripts/init-vault.sh
```

The script initializes Vault once and performs the first unseal. The temporary
file `~/.homelab-vault.XXXXXXXX/init.json` contains three keys and the root token.
Store the keys separately, secure the token in a password manager, and delete
the file after verifying the copies. Do not use the root token in applications.

After restarting or recreating the container, enter two distinct keys at
the prompts rather than passing them as command-line arguments:

```sh
docker exec -it vault vault operator unseal
docker exec -it vault vault operator unseal
docker exec vault vault status
```

The local UI uses `https://127.0.0.1:8200`. Trust the public CA at
`~/.config/homelab/vault-tls/ca.pem` in local clients. Only use HTTP for
first-time bootstrap. See the shared services guide for certificate renewal.
