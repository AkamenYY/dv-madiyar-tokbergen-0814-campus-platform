#!/bin/bash
# Node failure drill (k3s-2-nodes): drain the app off one node, prove it still answers, bring the node back.
#
# usage: ops/node-drill.sh [node-name]    default: the server node (campus/role=edge)
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"
case "${1:-}" in -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac

NODE="${1:-$(kubectl get nodes -l campus/role=edge -o jsonpath='{.items[0].metadata.name}')}"
[ -n "$NODE" ] || die "node not found"
URL="http://$(local_ip)" # Traefik on the server; same path as the Elastic IP

log "BEFORE: app pods per node"
kubectl -n campus get pods -l app.kubernetes.io/name=campus-app -o wide
log "draining app pods from $NODE (cordon + evict, PDB keeps >=1 replica up)"
kubectl drain "$NODE" --ignore-daemonsets --delete-emptydir-data \
  --pod-selector=app.kubernetes.io/name=campus-app --timeout=180s
kubectl get nodes
kubectl -n campus rollout status deployment/campus-app --timeout=5m
log "AFTER: all app pods rescheduled away from $NODE"
kubectl -n campus get pods -l app.kubernetes.io/name=campus-app -o wide
log "app still answers through the ingress:"
for i in $(seq 1 10); do
  printf '%2d ' "$i"; curl -s -o /dev/null -w '%{http_code} ' "$URL/readyz"
  curl -s "$URL/info" | jq -r .hostname; sleep 1
done
log "uncordon $NODE"
kubectl uncordon "$NODE"
kubectl get nodes
