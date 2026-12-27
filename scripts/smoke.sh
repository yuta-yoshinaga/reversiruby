#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/scripts/lib/smoke_checks.sh"
image=$("$root/scripts/dev.sh" --image)
"$root/scripts/migrate.sh"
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
id=$(docker run -d -p 127.0.0.1::3000 -u "$(id -u):$(id -g)" -e HOME=/tmp -e DISABLE_SPRING=1 -e RAILS_ENV=test -v "$root:/myapp" -w /myapp "$image" bundle exec rails server -b 0.0.0.0 -p 3000 -P /tmp/server.pid)
base="http://$(docker port "$id" 3000/tcp | head -n1)"
needle=$(grep -oi 'reversi' "$root/public/index.html" | head -n1)
smoke_checks "$base" "$jar" "$needle" "$image"
