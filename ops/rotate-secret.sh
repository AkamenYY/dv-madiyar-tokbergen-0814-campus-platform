#!/bin/bash
# Rotation test: rotate the app's MySQL password (app_rw) with zero downtime.
#   1) new password -> MySQL with RETAIN CURRENT PASSWORD (old + new both work for a while)
#   2) new password -> AWS Secrets Manager
#   3) External Secrets Operator re-syncs the k8s Secret (forced), app pods restart one by one
#   4) old password is discarded; healthcheck proves the app still works
# The password itself is never printed. Run on the k3s server as root.
#
# usage: ops/rotate-secret.sh
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"
case "${1:-}" in -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac

NS=campus
sql_root() { kubectl -n "$NS" exec -i mysql-0 -c mysql -- sh -c 'mysql --protocol=socket -uroot -p"$MYSQL_ROOT_PASSWORD"'; }
fingerprint() { kubectl -n "$NS" get secret campus-app-secrets -o jsonpath='{.data.DB_PASSWORD}' | base64 -d | sha256sum | cut -c1-12; }

NEW=$(gen_password)
log "secret fingerprint before: $(fingerprint)"

log "1/4 MySQL: set new password, keep the old one valid"
printf "ALTER USER 'app_rw'@'10.42.%%' IDENTIFIED BY '%s' RETAIN CURRENT PASSWORD;\n" "$NEW" | sql_root

log "2/4 AWS Secrets Manager: store the new value"
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT; chmod 600 "$tmp"
"$AWS" secretsmanager get-secret-value --secret-id "$SECRET_ID" --query SecretString --output text \
  | jq --arg p "$NEW" '.mysql_app_rw_password = $p' > "$tmp"
"$AWS" secretsmanager put-secret-value --secret-id "$SECRET_ID" --secret-string "file://$tmp" >/dev/null

log "3/4 force ESO sync and restart the app"
for es in campus-app-secrets mysql-secrets; do
  kubectl -n "$NS" annotate externalsecret "$es" force-sync="$(date +%s)" --overwrite >/dev/null
done
want=$(printf '%s' "$NEW" | sha256sum | cut -c1-12)
for _ in $(seq 1 30); do [ "$(fingerprint)" = "$want" ] && break; sleep 2; done
[ "$(fingerprint)" = "$want" ] || die "k8s secret was not updated by ESO"
log "secret fingerprint after:  $(fingerprint)"
kubectl -n "$NS" rollout restart deployment/campus-app
kubectl -n "$NS" rollout status deployment/campus-app --timeout=5m

log "4/4 discard the old password"
echo "ALTER USER 'app_rw'@'10.42.%' DISCARD OLD PASSWORD;" | sql_root
"$(dirname "$0")/healthcheck.sh" "http://$(local_ip)"
log "rotation done: app works with the new password, the old one no longer exists"
