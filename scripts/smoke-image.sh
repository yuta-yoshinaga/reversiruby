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
version=0123456789abcdef0123456789abcdef01234567
id=$(docker run -d -p 127.0.0.1::10000 -e PORT=10000 -e RENDER_GIT_COMMIT="$version" "$image")
base="http://$(docker port "$id" 10000/tcp | head -n1)"
version_body=$(curl -fsS --max-time 10 --retry 10 --retry-delay 1 --retry-all-errors "$base/version")
[[ $version_body == "$version" ]] || { echo 'smoke-image: /version returns RENDER_GIT_COMMIT' >&2; exit 1; }
needle=$(grep -oi 'reversi' "$root/public/index.html" | head -n1)
smoke_checks "$base" "$jar" "$needle" "$image"
smoke_production_errors "$base"
# The game must continue on a new server, as after a deploy.
docker rm -f "$id" >/dev/null
id=$(docker run -d -p 127.0.0.1::10000 -e PORT=10000 "$image")
base="http://$(docker port "$id" 10000/tcp | head -n1)"
smoke_expect '[SUCCESS]' '"param1":2,"param2":5,"param3":2' -- --retry 60 --retry-delay 1 --retry-all-errors -c "$jar" -b "$jar" -d 'func=resume' --data-urlencode "para=$smoke_settings" "$base/FrontController"
smoke_expect '[SUCCESS]' '"func":"Moves","param1":"1e3","param2":"1"' -- -c "$jar" -b "$jar" -d 'func=undo' "$base/FrontController"
for page in / /js/func.js; do
  page_headers=$(curl -fsSI --max-time 10 "$base$page")
  if ! grep -Eiq '^cache-control:[[:space:]]*no-cache([[:space:]]|$)' <<< "$page_headers"; then
    echo "missing cache-control on page files" >&2
    exit 1
  fi
  if ! grep -Eiq '^x-content-type-options:[[:space:]]*nosniff([[:space:]]|$)' <<< "$page_headers"; then
    echo "missing x-content-type-options on page files" >&2
    exit 1
  fi
  if ! grep -Eiq '^referrer-policy:[[:space:]]*same-origin([[:space:]]|$)' <<< "$page_headers"; then
    echo "missing referrer-policy on page files" >&2
    exit 1
  fi
done
