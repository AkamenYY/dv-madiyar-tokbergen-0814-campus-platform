#!/bin/bash
# One-time platform install on the k3s SERVER (run as root: `sudo -i`):
#   External Secrets Operator -> ClusterSecretStore (AWS Secrets Manager)
#   kube-prometheus-stack (Prometheus, Alertmanager, Grafana, node-exporter, kube-state-metrics)
#   k8s/platform: alert rules, Grafana dashboards, Fluent Bit -> CloudWatch Logs
#
# usage: ops/install-platform.sh
set -euo pipefail
# shellcheck source=ops/lib.sh
source "$(dirname "$0")/lib.sh"
cd "$(dirname "$0")/.."
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"

case "${1:-}" in -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
command -v helm >/dev/null || die "helm not installed (the server bootstrap installs it)"

log "nodes:"
kubectl get nodes -o wide
[ "$(kubectl get nodes --no-headers | grep -c ' Ready')" -ge 2 ] || die "need 2 Ready nodes (is the agent up?)"

helm repo add external-secrets https://charts.external-secrets.io >/dev/null
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update >/dev/null

log "installing External Secrets Operator"
helm upgrade --install external-secrets external-secrets/external-secrets \
  -n external-secrets --create-namespace --wait --timeout 10m

log "ClusterSecretStore + Grafana secrets"
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f k8s/platform/cluster-secret-store.yaml
kubectl apply -f k8s/platform/monitoring-secrets.yaml
for s in grafana-admin grafana-env; do
  for _ in $(seq 1 30); do kubectl -n monitoring get secret "$s" >/dev/null 2>&1 && break; sleep 5; done
  kubectl -n monitoring get secret "$s" >/dev/null || die "secret $s not synced: did you run ops/seed-secrets.sh?"
done

GRAFANA_HOST="grafana.$(dashed_ip).nip.io"
log "installing kube-prometheus-stack (Grafana at http://$GRAFANA_HOST)"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack -n monitoring \
  -f k8s/platform/kube-prometheus-stack-values.yaml \
  --set "grafana.ingress.hosts[0]=$GRAFANA_HOST" \
  --wait --timeout 15m

log "alert rules, dashboards, fluent-bit"
kubectl apply -k k8s/platform

log "done. versions:"
helm list -A
echo
echo "Grafana: http://$GRAFANA_HOST  (user admin, password: Secrets Manager key grafana_admin_password)"
