#!/usr/bin/env bash
set -euo pipefail

query() {
  docker exec -i "$MYSQL_CONTAINER" sh -ec '
    export MYSQL_PWD="$(cat "$MYSQL_PASSWORD_FILE")"
    exec mysql --batch --skip-column-names -u "$MYSQL_USER" "$MYSQL_DATABASE"
  '
}

# Never replay DDL over existing zone data or a partial installation.
tables=$(query <<< 'SHOW TABLES')
if [[ -z "$tables" ]]; then
  docker run --rm --network none --memory 64m --cpus 0.25 \
    --entrypoint cat "$POWERDNS_IMAGE" /usr/local/share/doc/pdns/schema.mysql.sql | query
  tables=$(query <<< 'SHOW TABLES')
fi

for table in domains records supermasters comments domainmetadata cryptokeys tsigkeys; do
  if ! grep -Fxq "$table" <<< "$tables"; then
    echo "Missing PowerDNS table: $table. Check the existing schema before continuing." >&2
    exit 1
  fi
done
