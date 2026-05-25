resource "kubernetes_service_account_v1" "cert_manager_sa" {
  count = var.vault_issuer_create ? 1 : 0
  metadata {
    name      = "${var.cert_manager_release_name}-vault-issuer"
    namespace = kubernetes_namespace_v1.cert_manager.metadata[0].name
  }
}
