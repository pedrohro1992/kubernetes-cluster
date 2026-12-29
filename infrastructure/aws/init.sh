#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
export AWS_REGION=us-east-1
account=$(aws sts get-caller-identity --query Account --output text)
bucket="homelab-terraform-state-$account-$AWS_REGION"
case "${1:-}" in
  first-boot)
    # Keep the local state recoverable if the initial apply or migration fails.
    dir="$HOME/.local/share/homelab/states/aws-bootstrap-$account"
    mkdir -p "$dir"
    if aws s3api head-bucket --bucket "$bucket" 2>/dev/null; then
      echo "Bucket exists. Use bootstrap, or recover an interrupted migration in $dir." >&2
      exit 1
    fi
    cp bootstrap/main.tf "$dir/"
    terraform -chdir="$dir" init
    terraform -chdir="$dir" apply
    cp bootstrap/backend.tf "$dir/"
    terraform -chdir="$dir" init -migrate-state -backend-config="bucket=$bucket"
    aws s3api head-object --bucket "$bucket" --key bootstrap/terraform.tfstate >/dev/null
    cp "$dir/.terraform.lock.hcl" bootstrap/
    set -- bootstrap
    ;;
  bootstrap|networking|vpn|homelab) ;;
  *) echo "Usage: $0 first-boot|bootstrap|networking|vpn|homelab" >&2; exit 2 ;;
esac
terraform -chdir="$1" init -backend-config="bucket=$bucket"
