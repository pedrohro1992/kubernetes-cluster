locals {
  github_issuer = "https://token.actions.githubusercontent.com"
}

resource "vault_jwt_auth_backend" "github" {
  path               = "github"
  type               = "jwt"
  oidc_discovery_url = local.github_issuer
  bound_issuer       = local.github_issuer
}

resource "vault_jwt_auth_backend_role" "deploy" {
  backend                 = vault_jwt_auth_backend.github.path
  role_name               = "homelab-dns"
  role_type               = "jwt"
  user_claim              = "repository_id"
  bound_audiences         = ["urn:homelab:powerdns"]
  token_policies          = [module.kv.dns_policy]
  token_no_default_policy = true
  token_ttl               = 300
  token_explicit_max_ttl  = 300
  bound_claims = {
    repository_id         = "1516036967"
    repository_owner_id   = "42972854"
    repository_visibility = "private"
    ref                   = "refs/heads/main"
    event_name            = "workflow_dispatch"
    workflow_ref          = "pedrohro1992/homelab-deployments/.github/workflows/terraform.yaml@refs/heads/main"
  }
}
