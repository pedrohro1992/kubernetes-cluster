#!/usr/bin/env bash
set -euo pipefail
umask 077

dir=${1:-"$HOME/.config/homelab/powerdns-admin"}
if [[ -L "$dir" || ! -O "$dir" || $(stat -c %a "$dir") != 700 ]]; then
  echo "Run init-powerdns-admin.sh first." >&2
  exit 1
fi

# Keep the initial password on the host, never in Terraform or the container environment.
file="$dir/initial-password"
set -C
if [[ ! -s "$file" ]]; then
  openssl rand -hex 24 > "$file"
fi

docker exec -i pdns-admin python -c '
import sys
from powerdnsadmin import create_app
from powerdnsadmin.models.user import User
from powerdnsadmin.models.setting import Setting

with create_app().app_context():
    if Setting().get("signup_enabled"):
        sys.exit("Disable public registration before creating the first administrator.")
    if User.query.count():
        print("Accounts already exist. No password was changed.")
        sys.exit(0)
    user = User(username="admin", firstname="Homelab", lastname="Admin",
                email="admin@homelab.invalid", plain_text_password=sys.stdin.read().strip())
    result = user.create_local_user()
    if not result["status"]:
        sys.exit(result["msg"])
    print("Created the initial admin account. Change its password after signing in.")
' < "$file"
