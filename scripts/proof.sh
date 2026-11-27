#!/usr/bin/env bash
# Exercise a running service and save evidence to docs/proof/<date>/.
set -euo pipefail
URL="${1:-http://127.0.0.1:8000}"
OUT="docs/proof/$(date +%Y-%m-%d)"
mkdir -p "$OUT"

curl -s "$URL/healthz" | tee "$OUT/healthz.json"; echo
[ "${SKIP_INGEST:-0}" = "1" ] || { curl -s -X POST "$URL/ingest" | tee "$OUT/ingest.json"; echo; }

ask() { curl -s -X POST "$URL/ask" -H 'content-type: application/json' -d "{\"question\": \"$1\"}"; }

i=0
while IFS= read -r q; do
  [ -z "$q" ] && continue
  i=$((i+1)); echo "Q$i: $q"
  ask "$q" | tee "$OUT/ask-$i.json"; echo
done <<'EOF'
When are production deployments allowed?
How do I roll back a bad release?
What does a team get when it onboards to Orbit?
What is the capital of France?
EOF

curl -s "$URL/metrics" | tee "$OUT/metrics.json"; echo
echo "Saved evidence to $OUT"
