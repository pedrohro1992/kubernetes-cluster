resource "helm_release" "cert_manager" {
  name             = var.cert_manager_release_name
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  version          = "1.17.1"
  namespace        = kubernetes_namespace_v1.cert_manager.metadata[0].name
  create_namespace = false

  values = [
    templatefile("${path.module}/templates/cert-manager-values.yaml", {
      replica_count = 1
      sa_name       = var.cert_manager_release_name
    })
  ]

  depends_on = [kubernetes_service_account_v1.cert_manager_sa]
}
