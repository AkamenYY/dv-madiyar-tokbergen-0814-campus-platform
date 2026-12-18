#!/bin/bash
# Generate every campus password and store them as ONE JSON secret in AWS Secrets Manager
# (the placeholder "dv-madiyar-tokbergen-0814/campus" is created by Terraform without a value).
# Values are never printed. Run once, before the first deploy (laptop with lab creds, or the server).
#
# usage: seed-secrets.sh [--force]    --force overwrites existing values (breaks a running DB!)
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"

case "${1:-}" in
  -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  --force|"") ;;
  *) echo "unknown option: $1" >&2; exit 2 ;;
esac

"$AWS" secretsmanager describe-secret --secret-id "$SECRET_ID" >/dev/null 2>&1 \
  || die "secret $SECRET_ID not found: run terraform apply first"

if "$AWS" secretsmanager get-secret-value --secret-id "$SECRET_ID" >/dev/null 2>&1 && [ "${1:-}" != "--force" ]; then
  echo "secret $SECRET_ID already has a value; nothing to do (use --force to regenerate)"
  exit 0
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
chmod 600 "$tmp"
jq -n \
  --arg a "$(gen_password)" --arg b "$(gen_password)" --arg c "$(gen_password)" \
  --arg d "$(gen_password)" --arg e "$(gen_password)" --arg f "$(gen_password)" \
  --arg g "$(gen_password)" --arg h "$(openssl rand -hex 32)" --arg i "$(gen_password)" \
  '{mysql_root_password:$a, mysql_admin_password:$b, mysql_app_rw_password:$c,
    mysql_app_ro_password:$d, mysql_exporter_password:$e, clickhouse_password:$f,
    clickhouse_grafana_password:$g, app_secret_key:$h, grafana_admin_password:$i}' > "$tmp"
"$AWS" secretsmanager put-secret-value --secret-id "$SECRET_ID" --secret-string "file://$tmp" >/dev/null
echo "stored keys in $SECRET_ID:"
"$AWS" secretsmanager get-secret-value --secret-id "$SECRET_ID" --query SecretString --output text | jq -r 'keys[]' | sed 's/^/  - /'
