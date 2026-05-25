resource "kubectl_manifest" "cert_manager_vault_policy" {
  yaml_body = templatefile("${path.module}/templates/vault-policy.yaml", {
    namespace              = kubernetes_namespace_v1.cert_manager.metadata[0].name
    cert_manager_role_name = var.cert_manager_role_name
  })

  depends_on = [helm_release.cert_manager]
}

resource "kubectl_manifest" "cert_manager_vault_role_binding" {
  yaml_body = templatefile("${path.module}/templates/vault-role-binding.yaml", {
    namespace       = kubernetes_namespace_v1.cert_manager.metadata[0].name
    service_account = kubernetes_service_account_v1.cert_manager_sa[0].metadata[0].name
  })

  # Mantém a árvore de dependências estrita para o ciclo do operador
  depends_on = [
    kubectl_manifest.cert_manager_vault_policy
  ]
}
