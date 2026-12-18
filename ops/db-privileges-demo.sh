#!/bin/bash
# Proof of least privilege + password policy for the report (section 7). Run on the k3s server.
#   app_ro: SELECT ok, INSERT denied   |   app_rw: INSERT ok, DROP TABLE denied
#   validate_password settings (variant: length 13, no symbol required) + a weak password rejected
#
# usage: ops/db-privileges-demo.sh
set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
NS=campus

# a throw-away client pod in the pod network (users are only allowed from 10.42.%)
kubectl -n "$NS" apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: mysql-client
  labels: { app.kubernetes.io/name: mysql-client }
spec:
  automountServiceAccountToken: false
  restartPolicy: Never
  containers:
    - name: client
      image: mysql:8.4.6
      command: ["sleep", "900"]
      envFrom: [{ secretRef: { name: mysql-secrets } }]
YAML
trap 'kubectl -n "$NS" delete pod mysql-client --wait=false >/dev/null 2>&1 || true' EXIT
kubectl -n "$NS" wait --for=condition=Ready pod/mysql-client --timeout=180s >/dev/null

run() { kubectl -n "$NS" exec mysql-client -- bash -c "$1"; }
as_user() { echo "mysql -h mysql -u $1 -p\"\$$2\" campus -e \"$3\""; }

echo "===== app_ro: SELECT (allowed)"
run "$(as_user app_ro MYSQL_APP_RO_PASSWORD 'SELECT COUNT(*) AS items FROM items')"
echo "===== app_ro: INSERT (must be DENIED)"
run "$(as_user app_ro MYSQL_APP_RO_PASSWORD "INSERT INTO items(title,description,created_at) VALUES('ro-test','',NOW())")" \
  && { echo "UNEXPECTED: app_ro could insert"; exit 1; } || echo "-> denied, as expected"
echo "===== app_rw: INSERT + DELETE (allowed)"
run "$(as_user app_rw MYSQL_APP_RW_PASSWORD "INSERT INTO items(title,description,created_at) VALUES('rw-test','',NOW()); DELETE FROM items WHERE title='rw-test'; SELECT 'insert+delete ok' AS result")"
echo "===== app_rw: DROP TABLE (must be DENIED)"
run "$(as_user app_rw MYSQL_APP_RW_PASSWORD 'DROP TABLE items')" \
  && { echo "UNEXPECTED: app_rw could drop"; exit 1; } || echo "-> denied, as expected"
echo "===== grants"
for u in admin app_rw app_ro; do
  run "$(as_user admin MYSQL_ADMIN_PASSWORD "SHOW GRANTS FOR '$u'@'10.42.%'")" 2>/dev/null || true
done

root() { kubectl -n "$NS" exec -i mysql-0 -c mysql -- sh -c 'mysql --protocol=socket -uroot -p"$MYSQL_ROOT_PASSWORD" 2>&1'; }
echo "===== password policy in MySQL (validate_password)"
echo "SHOW VARIABLES LIKE 'validate_password%';" | root
echo "===== weak password must be REJECTED by MySQL"
echo "CREATE USER 'weak_demo'@'10.42.%' IDENTIFIED BY 'guestlecture1';" | root || true
echo "===== 13 chars, upper+lower+digit, no symbol: ACCEPTED (then removed)"
echo "CREATE USER 'ok_demo'@'10.42.%' IDENTIFIED BY 'GuestLect2026'; DROP USER 'ok_demo'@'10.42.%'; SELECT 'accepted' AS result;" | root
