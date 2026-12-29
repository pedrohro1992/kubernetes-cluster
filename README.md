# Homelab Kubernetes Cluster

Public Terraform source for a private, WireGuard-only homelab Kubernetes
platform. The repository contains reusable infrastructure modules and public
deployment configuration; credentials, private keys, Terraform state and
deployment-only workflow configuration belong in the private
`homelab-deployments` repository.

## Current status

EPICs 01–13 are complete. EPIC 14 (Kubernetes integration) is designed but not
yet implemented. The current `clusters/kind/homelab-infra-services` root and
`modules/blueprint` still represent the legacy combined approach and must not
be treated as the final deployment workflow.

The next implementation milestone is to split the platform into:

1. A host-local Kind root that creates the cluster, baseline namespaces, RBAC,
   host-local administrator kubeconfig, public cluster metadata and CoreDNS
   forwarding.
2. A runner-managed add-on root that uses a short-lived Vault-issued
   Kubernetes credential and installs the platform operators.

### Next step

Before pausing the project, stop the homelab compute instance and destroy the
VPN stack to avoid continuing VPN and Elastic IP charges:

```bash
make aws-stop
terraform -chdir=infrastructure/aws/vpn destroy
```

Keep the encrypted Terraform states, EBS snapshots, Vault recovery material and
the pinned deployment revision. When returning to the project, recreate the
VPN first, start the compute instance, verify access through WireGuard and
resume with the EPIC 14 implementation. Do not destroy the S3 state bucket or
the protected data volume unless a full reset is explicitly intended.

## Architecture and security goals

- AWS private compute runs the homelab workload; WireGuard is the only
  administrative entry point.
- The compute instance has no public IP and does not expose public SSH.
- Docker, Vault, PowerDNS and the GitHub Actions runner run on isolated Docker
  networks with explicit CPU and memory limits.
- Terraform state is kept in encrypted local or S3-backed storage outside this
  public repository.
- Secrets, private keys, unseal shares and permanent access tokens must never
  be committed or placed in Terraform state.
- GitHub-hosted runners perform ordinary validation. Infrastructure deployment
  uses a restricted private self-hosted runner.

## Planned Kubernetes platform

The planned platform includes:

- Kind with Calico CNI and the `cacetinho.internal.infra` CoreDNS zone
  forwarded to PowerDNS.
- OpenEBS local persistent volumes backed by host storage.
- VaultWeaver for Vault policies and Kubernetes authentication roles.
- cert-manager with a Vault issuer.
- External Secrets Operator backed by Vault.
- CloudNativePG.
- Envoy Gateway and Gateway API, replacing the legacy ingress-nginx path.
- Baseline namespaces and RBAC for the platform and deployment runner.

The exact versions and module responsibilities are documented in
[`AGENTS.md`](AGENTS.md) and will be updated as EPIC 14 is implemented.

## Repository layout

```text
.
├── clusters/                       # Terraform environment roots
│   └── kind/
│       └── homelab-infra-services/ # Legacy combined root; pending split
├── infrastructure/
│   ├── aws/                        # AWS networking, VPN and private compute
│   ├── docker/                     # Docker host services
│   └── shared-services/            # PowerDNS and local Vault bootstrap
├── modules/                        # Reusable Terraform modules
├── ansible/                        # Private Ubuntu host bootstrap
├── .github/workflows/              # Public validation workflows
├── AGENTS.md                       # Operator inventory and EPIC 14 design
└── Makefile                        # Local AWS and host operation shortcuts
```

## Validation

Public Terraform roots can be validated without connecting to the homelab:

```bash
terraform fmt -check -recursive
terraform -chdir=infrastructure/aws/homelab test
```

The complete validation workflow is defined in
`.github/workflows/terraform-validate.yaml`.

## Deployment

Deployment is intentionally not documented as a direct public-repository
`terraform apply`. Use the private `homelab-deployments` repository, review the
pinned public commit and the generated plan, then dispatch the approved
operation through the restricted self-hosted runner.

For host lifecycle operations, use the repository Makefile:

```bash
make aws-start
make aws-health
make aws-stop
```

These commands assume that AWS credentials and the WireGuard connection are
already configured.

## Related documentation

- [`AGENTS.md`](AGENTS.md): managed operators, versions and pending
  Kubernetes integration boundaries.
- [`infrastructure/shared-services/homelab/README.md`](infrastructure/shared-services/homelab/README.md):
  shared services and Vault bootstrap.
- Private deployment repository:
  `https://github.com/pedrohro1992/homelab-deployments`
