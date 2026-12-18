#!/bin/bash
# Health check of a running campus-app: liveness, readiness (DB + storage) and version.
#
# usage: healthcheck.sh [BASE_URL] [Host-header]
#   healthcheck.sh http://44.1.2.3
#   healthcheck.sh http://staging.44-1-2-3.nip.io
# exit 0 = healthy, 1 = unhealthy, 2 = usage error
set -euo pipefail

usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
case "${1:-}" in -h|--help) usage ;; esac

BASE="${1:-http://127.0.0.1}"
HOST_HDR=()
[ -n "${2:-}" ] && HOST_HDR=(-H "Host: $2")

fail=0
check() {
  local path="$1" expect="$2" code
  code=$(curl -s -o /tmp/hc.body -w '%{http_code}' --max-time 5 "${HOST_HDR[@]}" "$BASE$path" || echo 000)
  if [ "$code" = "$expect" ]; then
    echo "OK    $path -> $code $(head -c 200 /tmp/hc.body)"
  else
    echo "FAIL  $path -> $code (expected $expect) $(head -c 200 /tmp/hc.body)"
    fail=1
  fi
}

check /healthz 200
check /readyz 200
check /info 200
rm -f /tmp/hc.body
[ "$fail" -eq 0 ] && echo "HEALTHY: $BASE" || { echo "UNHEALTHY: $BASE" >&2; exit 1; }
