#!/bin/bash
# Roll campus-app back to the previous (or a given) revision. Also used by rollback.yml.
#
# usage: ops/rollback.sh <staging|prod> [revision]
#   ops/rollback.sh prod        -> previous revision
#   ops/rollback.sh prod 3      -> revision 3 from `kubectl -n campus rollout history deploy/campus-app`
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"

ENV="${1:-}"; REV="${2:-}"
case "$ENV" in
  prod) NS=campus ;;
  staging) NS=campus-staging ;;
  *) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

log "history before:"
kubectl -n "$NS" rollout history deployment/campus-app
if [ -n "$REV" ]; then
  kubectl -n "$NS" rollout undo deployment/campus-app --to-revision="$REV"
else
  kubectl -n "$NS" rollout undo deployment/campus-app
fi
kubectl -n "$NS" rollout status deployment/campus-app --timeout=5m
log "now running image:"
kubectl -n "$NS" get deployment campus-app -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
log "now reporting version:"
kubectl -n "$NS" get deployment campus-app \
  -o jsonpath='{range .spec.template.spec.containers[0].env[*]}{.name}={.value}{"\n"}{end}'
