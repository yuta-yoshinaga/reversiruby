#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/scripts/lib/smoke_checks.sh"
image=${1:?usage: smoke-image.sh <image>}
jar=$(mktemp)
id=
cleanup() {
  status=$?
  trap - EXIT
  if [[ -n $id && $status -ne 0 ]]; then docker logs "$id" >&2 || true; fi
  if [[ -n $id ]]; then docker rm -f "$id" >/dev/null 2>&1 || true; fi
  rm -f "$jar"
  exit "$status"
}
trap cleanup EXIT
id=$(docker run -d -p 127.0.0.1::10000 -e PORT=10000 "$image")
base="http://$(docker port "$id" 10000/tcp | head -n1)"
needle=$(grep -oi 'reversi' "$root/public/index.html" | head -n1)
smoke_checks "$base" "$jar" "$needle" "$image"
smoke_production_errors "$base"
