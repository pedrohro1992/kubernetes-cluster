# Cluster Agents and Operators

This document records the Terraform-managed Kubernetes operators, their
responsibilities and the intended EPIC 14 integration boundaries. It is
documentation, not a claim that every listed component is already deployed.

## Implementation status

EPICs 01–13 are complete. EPIC 14 is currently **designed but pending
implementation**.

The legacy `modules/blueprint` module combines Kind creation and add-on
deployment. The target architecture separates those concerns:

- `clusters/kind/homelab-cluster`: host-local Kind creation, baseline RBAC,
  administrator kubeconfig, cluster metadata and CoreDNS forwarding.
- `clusters/kind/homelab-infra-services`: runner-managed add-ons using a
  temporary Vault-issued Kubernetes token.
- `infrastructure/shared-services/homelab/bootstrap`: local-only Vault
  Kubernetes auth, Kubernetes secrets engine and GitHub OIDC configuration.

Until this split is implemented and validated, do not use the legacy blueprint
as a production deployment procedure.

## Baseline namespaces and access

The host-local root is expected to create these namespaces before installing
add-ons:

`platform-system`, `vault-system`, `vaultweaver`, `cert-manager`,
`external-secrets`, `openebs`, `tigera-operator`, `cnpg-system` and
`gateway-system`.

The planned service accounts are:

- `platform-system/homelab-deployer`: temporary add-on deployment identity.
- `vault-system/vault-auth`: TokenReview delegation for Vault Kubernetes auth.
- `vault-system/vault-token-creator`: permission to create tokens for
  `homelab-deployer`.
- `vaultweaver/vaultweaver-controller-manager`: VaultWeaver controller identity.

The runner must never receive the host administrator kubeconfig or Vault
administrator token. It should receive only a short-lived Kubernetes token
from the Vault `kubernetes-creds` secrets engine.

## Core infrastructure agents

### Calico (Tigera Operator)

- **Module:** `modules/calico`
- **Purpose:** CNI networking and Kubernetes network policy.
- **Chart:** `tigera-operator`
- **Repository:** `https://docs.tigera.io/calico/charts`
- **Version:** `v3.31.3`
- **Namespace:** `tigera-operator`
- **Status:** module exists; final split-root integration is pending.

### OpenEBS

- **Module:** `modules/open-ebs`
- **Purpose:** local persistent volumes backed by host-mounted storage.
- **Chart:** `openebs`
- **Repository:** `https://openebs.github.io/openebs`
- **Version:** `4.1.3`
- **Namespace:** `openebs`
- **Planned storage path:** `/var/openebs` inside Kind nodes.
- **Status:** values and storage-class reconciliation are pending.

## Operational operators

### CloudNativePG

- **Module:** `modules/cloudnative-pg`
- **Purpose:** PostgreSQL cluster lifecycle, high availability and backups.
- **Chart:** `cloudnative-pg`
- **Repository:** `https://cloudnative-pg.github.io/charts`
- **Version:** `0.22.1`
- **Namespace:** `cnpg-system`
- **Status:** module exists; final split-root integration is pending.

### VaultWeaver

- **Module:** `modules/vaultweaver`
- **Purpose:** reconcile Vault policies and Kubernetes-auth role bindings.
- **Chart:** `vaultweaver`
- **Repository:** `oci://registry-1.docker.io/phroliveira`
- **Version:** `0.1.1`
- **Namespace:** `vaultweaver`
- **Controller service account:** `vaultweaver-controller-manager`
- **Status:** legacy static-token and Terraform Vault-auth resources must be
  removed before the new bootstrap-owned integration is applied.

### cert-manager

- **Module:** `modules/cert-manager`
- **Purpose:** certificate issuance through Vault PKI.
- **Chart:** `cert-manager`
- **Repository:** `https://charts.jetstack.io`
- **Version:** `1.17.1`
- **Namespace:** `cert-manager`
- **Planned integration:** a Vault `Issuer` using the
  `cert-manager-vault-issuer` service account and VaultWeaver-managed policy.
- **Status:** issuer RBAC and final issuer resources are pending.

### External Secrets Operator

- **Module:** `modules/external-secrets-operator`
- **Purpose:** synchronize secrets from Vault into Kubernetes Secrets.
- **Chart:** `external-secrets`
- **Repository:** `https://charts.external-secrets.io`
- **Version:** `2.0.1`
- **Namespace:** `external-secrets`
- **Controller service account:** `external-secrets`
- **Planned integration:** Vault `ClusterSecretStore` using Kubernetes auth.
- **Status:** service-account naming and Vault integration are pending.

### Platform Operator

- **Module:** `modules/platform-operator`
- **Purpose:** manage platform-specific custom resources.
- **Chart:** `platform-operator`
- **Repository:** `oci://registry-1.docker.io/phroliveira`
- **Version:** `2.0.3`
- **Namespace:** `platform-system`
- **Status:** module exists; final split-root integration is pending.

## Traffic and access

### Envoy Gateway

- **Planned module:** `modules/gateway-api`
- **Purpose:** Gateway API implementation for cluster application traffic.
- **Chart:** `gateway-helm`
- **Version:** `1.10.1`
- **Namespace:** `gateway-system`
- **Planned ports:** NodePorts `30080` and `30443`, mapped to host ports 80 and
  443.
- **Status:** module, GatewayClass, sample Gateway and HTTPRoute are pending.

Ingress-nginx is a legacy component and is not part of the planned EPIC 14
target architecture.

## DNS and Vault boundaries

- PowerDNS remains authoritative for `cacetinho.internal.infra`.
- CoreDNS will forward that zone to PowerDNS at `172.18.0.14`.
- PowerDNS must allow queries originating from the Kind network.
- The local bootstrap root owns Vault Kubernetes auth, the Kubernetes secrets
  engine and GitHub OIDC roles.
- Add-on Terraform must not use a Vault administrator token or manage Vault
  authentication mounts directly.

## Summary

| Component | Namespace | Version | Status |
|---|---|---:|---|
| Calico | `tigera-operator` | `v3.31.3` | Existing module; integration pending |
| OpenEBS | `openebs` | `4.1.3` | Storage redesign pending |
| CloudNativePG | `cnpg-system` | `0.22.1` | Integration pending |
| VaultWeaver | `vaultweaver` | `0.1.1` | Legacy auth removal pending |
| cert-manager | `cert-manager` | `1.17.1` | Vault issuer pending |
| External Secrets | `external-secrets` | `2.0.1` | Vault store pending |
| Platform Operator | `platform-system` | `2.0.3` | Integration pending |
| Envoy Gateway | `gateway-system` | `1.10.1` | New module pending |
