module "cluster_kind" {
  source       = "../kind"
  count        = local.cluster_type_kind ? 1 : 0
  cluster_name = var.cluster_name

  disable_default_cni    = var.disable_default_cni
  extra_port_mappings    = var.extra_port_mappings
  nodes                  = var.nodes
  create_cluster_storage = var.create_cluster_storage
}

module "calico_network" {
  source = "../calico"

  cluster_provider = var.cluster_provider

  depends_on = [module.cluster_kind]
}

module "open_ebs_storage" {
  source = "../open-ebs"

  depends_on = [module.calico_network]
}

module "vaultreaver" {
  source = "../vaultweaver"

  cluster_name       = var.cluster_name
  kubernetes_ca_cert = base64decode(module.cluster_kind[0].cluster_ca_certificate)

  vault_addr = "https://vault.${var.coredns_custom_zone}:8200"

}

module "platform_operator" {
  source = "../platform-operator"

  depends_on = [module.open_ebs_storage]
}


module "cert-manager" {
  source = "../cert-manager"

  vault_issuer_create = true
  # The shared-services bootstrap owns both CA mounts and signing roles.
  enable_pki_config = false

  depends_on = [module.vaultreaver]
}

module "cloudnative_pg" {
  source = "../cloudnative-pg"

  depends_on = [module.open_ebs_storage]
}


module "external_secrets_operator" {
  source = "../external-secrets-operator"

  depends_on = [module.cloudnative_pg]
}

module "ingress_nginx" {
  source     = "../ingress-nginx"
  depends_on = [module.external_secrets_operator]
}
