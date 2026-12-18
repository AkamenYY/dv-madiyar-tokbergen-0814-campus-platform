#!/bin/bash
# Load test from inside the cluster (hey). Use it for the HPA demo and for the zero-error
# rolling update demo (run it, then deploy/rollback in a second terminal; every response must be 200).
#
# usage: ops/load-test.sh [duration=3m] [concurrency=40] [path=/api/items]
set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
DURATION="${1:-3m}"; CONC="${2:-40}"; P="${3:-/api/items}"
kubectl -n campus run "hey-$(date +%s)" --rm -i --restart=Never --image=williamyeh/hey:latest -- \
  -z "$DURATION" -c "$CONC" "http://campus-app.campus.svc.cluster.local$P"
