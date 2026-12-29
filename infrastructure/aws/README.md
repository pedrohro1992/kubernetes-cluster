# AWS homelab

Use a dedicated AWS CLI profile with short-lived credentials in `us-east-1`.
Install Terraform 1.14.4+, AWS CLI v2, OpenSSH, WireGuard tools and Ansible
with `ansible.posix` and `community.general`. Run from `infrastructure/aws`.
The AMI is pinned to a Canonical Ubuntu 24.04 amd64 image in this region.

## First installation

```bash
aws sts get-caller-identity
read -r -p 'Budget alerts email: ' TF_VAR_budget_email
export TF_VAR_budget_email
bash init.sh first-boot
unset TF_VAR_budget_email
bash init.sh networking
terraform -chdir=networking apply
bash client.sh init
bash init.sh vpn
terraform -chdir=vpn apply
```

Use `bash init.sh bootstrap` for an existing backend. The initial state and
migration backup are outside the checkout. The S3 bucket has versioning,
native locks, encryption and public access blocking. Budget subscriber
addresses are in the restricted bootstrap state. Do not use legacy states.

The USD 50 account-wide budget alerts on actual spend above 50%, 80% and
100%. Reports can lag. This is not a spending cap. The gateway, IPv4 and
EBS volumes incur charges independently of the lab's uptime.

## VPN

The gateway boots PiVPN using cloud-init because there is no public SSH
or SSM login. The ENI routes the WireGuard subnet and provides outbound
HTTP/HTTPS NAT. Only UDP 51820 is open publicly. The administrator peer is
managed through the instance template, not `pivpn add`. Private keys stay
on the originating device. Protect `~/.ssh/homelab-aws` and the client
directory. Replacing the gateway changes the server key.

```bash
bash client.sh
ssh -i ~/.ssh/homelab-aws ubuntu@10.215.24.1
```

Before SSH, import `~/.config/homelab/aws/homelab.conf` in WireGuard and
activate the tunnel on one device. Compare SSH host fingerprints to the
EC2 console output. If key extraction fails, check cloud-init logs via
`aws ec2 get-console-output --latest --instance-id "$(terraform -chdir=vpn output -raw instance_id)"`.
Do not share console output or the profile. The tunnel routes only the
gateway and lab addresses. No VPN DNS override is needed.

## Compute

Confirm that both types are offered in `us-east-1a`, the regional Standard
Spot quota has 16 free vCPUs and the gateway tunnel works. The gateway
uses a separate On-Demand quota. The lab uses persistent Spot with stop
on interruption. AWS can resume an interrupted instance when capacity returns;
manual stops require a manual start. Spot prices and capacity vary. The lab
starts billing immediately on apply. Verify the stop timer after first boot.

```bash
bash init.sh homelab
terraform -chdir=homelab apply
bash lab.sh ssh
# On the remote host: systemctl list-timers homelab-stop.timer
bash lab.sh configure
bash lab.sh stop
```

Use `bash lab.sh start`, `status`, `ssh`, `cost` and `stop` as needed.
The guest timer requests shutdown two hours after boot or at 01:00 São
Paulo time. EventBridge Scheduler independently requests a daily stop at
01:00. Manually stop the EC2 instance if bootstrap fails. Stopping keeps both disks. The data volume
is protected against Terraform destruction and persists across host replacement.
The administrator's Docker group membership is equivalent to root access.
Docker and containerd storage are bind-mounted from `/data`.

## Fresh service deployment

After `bash lab.sh configure`, run `bash prepare-services.sh` from this
directory. This syncs the Docker and shared-services source trees, excluding
ignored files. It initializes the two backends and fresh service credentials.
The remote checkout is `/data/homelab/source`. Keep the AWS-specific
`terraform.tfvars` there. `make aws-sync` updates source files only; review
removed files manually as it never deletes remote files.

On the host (`make aws-ssh` from the repository root), follow the
[Docker](../docker/homelab/README.md) and
[shared services](../shared-services/homelab/README.md) first-install
instructions. Use HTTP only for the first Vault bootstrap. Transfer the
recovery material over SSH to protected offline storage before removing
the temporary EC2 copy. Never copy an existing WSL state or registration.

Run `bash register-runner.sh` locally with `gh` authenticated. The private
workflow must target `homelab, aws`. Verify the runner healthcheck before
running the `shared` DNS plan. Review the plan and SHA on the private host
in `/data/homelab/states/runner/shared` before dispatching apply.

After a stop/start, connect WireGuard and run `make aws-unseal` from the
repository root. Supply two distinct shares at the hidden prompts. Until
unsealed, Vault cannot authenticate the deployment workflow. Use
`make aws-tunnel` in a separate terminal for `https://127.0.0.1:18200`
(Vault) and `http://127.0.0.1:19191` (PowerDNS Admin). Trust only the new
public CA from `/data/homelab/config/vault-tls/ca.pem`. Query internal DNS
on the EC2 host with `dig @127.0.0.1 -p 1053 vault.cacetinho.internal.infra`.

## Daily operations and cost controls

From the repository root, use an authenticated AWS CLI and GitHub CLI.
The commands read the instance and volume IDs from the compute state.

```bash
make aws-cost
make aws-start
# Activate WireGuard before connecting to the private host.
make aws-unseal
make aws-health
make aws-ssh
make aws-stop
```

`aws-start` waits for EC2 status checks, not application readiness. Spot
capacity may be unavailable. Immediately after stopping, the request can
remain marked for stop; the command retries that error for up to five
minutes. `aws-health` checks mounts, systemd, container health, Vault TLS,
the admin login page, TCP/UDP DNS and the registered GitHub runner.

`aws-stop` checks the private runner before requesting an EC2 stop. Avoid
dispatching new jobs during shutdown. This check is not a lock and does
not delay Spot interruptions, the guest timer or the nightly AWS schedule.
If GitHub is unavailable, check active jobs locally and use **Stop instance**
in EC2 when necessary. Never terminate the instance to pause billing.
The `homelab-services` systemd unit stops the runner first and MySQL last
before Docker exits. On boot, it starts the services it stopped in reverse
order. Inspect `sudo journalctl -u homelab-services -b -1` on the host.

Keep the Vault Shamir shares separate from AWS, Docker and Terraform.
Manual unseal avoids giving the host access to an automatic KMS unseal key.
The runner may reconnect before Vault is ready. Unseal before any job.

`aws-cost` shows the account budget and current Linux Spot rate in the
instance's AZ. The rate is variable; the budget is not a hard cap. Include
the gateway, IPv4, disks, snapshots, S3 and transfer when planning usage.

## Encrypted data snapshots

Amazon Data Lifecycle Manager targets the `homelab-data` EBS volume only.
It schedules a daily snapshot at 05:00 UTC (02:00 São Paulo), retaining
the latest three policy snapshots. Execution may start within the following
hour. The schedule follows the nightly stop but does not require the host
to be off. Online snapshots are crash-consistent, not database dumps.

```bash
make aws-snapshots
# Optional offline checkpoint before a risky change:
make aws-stop
make aws-snapshot
make aws-snapshots
```

Manual checkpoints are asynchronous and tagged `BackupSet=homelab-manual`.
They incur storage charges until explicitly removed; the daily policy never
expires them. Check for `completed` and `Encrypted=true` before relying on
a snapshot. Snapshots cover runtime storage, credentials and local states,
not the system disk, VPN, S3 backend or Vault recovery shares. To recover,
create a separate encrypted volume in the lab AZ, attach it to an isolated
host and validate contents before any cutover. Never run two copies of
the same runner registration.
