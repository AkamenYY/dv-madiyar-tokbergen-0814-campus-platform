#!/bin/bash
# Add a few demo items (guest lectures) through the public API.
# usage: ops/seed-lectures.sh <base-url>     e.g. ops/seed-lectures.sh http://44.1.2.3
set -euo pipefail
BASE="${1:-}"
[ -n "$BASE" ] && [ "$BASE" != "-h" ] || { sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while IFS='|' read -r title desc; do
  curl -sf -X POST "$BASE/api/items" -H 'content-type: application/json' \
    -d "$(jq -n --arg t "$title" --arg d "$desc" '{title:$t, description:$d}')" | jq -c '{id, title}'
done <<'DATA'
Kubernetes in production: lessons from a fintech|Guest lecture by an SRE from Kaspi.kz, room 401
From startup idea to MVP in 30 days|Guest lecture by a founder from Astana Hub
Observability 101: metrics, logs, traces|Guest lecture by a platform engineer, online
Secure CI/CD pipelines|Guest lecture on supply-chain security and secret scanning
Data engineering with ClickHouse|Guest lecture on analytics at scale
DATA
