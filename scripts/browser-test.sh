#!/usr/bin/env bash
# Run reversigo's live browser test against a locally started image.
# Usage: browser-test.sh <image>
set -euo pipefail
image=${1:?image is required}
id=''
cleanup() {
  local rc=$?
  if [[ $rc -ne 0 && -n $id ]]; then docker logs "$id" >&2 || true; fi
  if [[ -n $id ]]; then docker rm -f "$id" >/dev/null 2>&1 || true; fi
  exit "$rc"
}
trap cleanup EXIT

(cd reversigo/e2e && npm ci && npx playwright install --with-deps --only-shell chromium)
id=$(docker run -d -p 127.0.0.1::10000 -e PORT=10000 "$image")
base="http://$(docker port "$id" 10000/tcp | head -n1)"
for _ in {1..60}; do
  if curl -fsS --max-time 2 "$base/" >/dev/null; then break; fi
  sleep 1
done
curl -fsS --max-time 2 "$base/" >/dev/null
(cd reversigo/e2e && node live.js "$base/")
echo "$image passed the browser test"
