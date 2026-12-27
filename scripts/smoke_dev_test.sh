#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/other"
cat >"$tmp/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  image) exit 0 ;;
  run) printf 'container-id\n' ;;
  port) printf '127.0.0.1:43210\n' ;;
  logs) ;;
  rm) printf '%s\n' "$*" >>"$DOCKER_CALLS" ;;
  *) echo "unexpected docker command: $*" >&2; exit 2 ;;
esac
DOCKER
cat >"$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -euo pipefail
args="$*"
if [[ "$args" == *"/js/func.js"* ]]; then
  printf 'FrontController\n'
elif [[ "$args" == *"/FrontController"* ]]; then
  if [[ "$args" == *"func=reversiPlay"* ]]; then
    if [[ ${CURL_PLAY_RESPONSE:-success} == success ]]; then
      printf '[SUCCESS] DrawSingle\n'
    else
      printf 'no move\n'
    fi
  else
    printf '[SUCCESS]\n'
  fi
elif [[ "$args" == *"127.0.0.1:43210/"* ]]; then
  printf 'Reversi\n'
else
  echo "unexpected curl command: $args" >&2; exit 2
fi
CURL
chmod +x "$tmp/bin/docker" "$tmp/bin/curl"

export PATH="$tmp/bin:$PATH" DOCKER_CALLS="$tmp/docker.calls"
set +e
CURL_PLAY_RESPONSE=failure "$root/scripts/smoke.sh" >"$tmp/failure.out" 2>&1
failure_status=$?
set -e
if [[ $failure_status -eq 0 ]]; then
  echo "smoke.sh accepted a failed reversiPlay response" >&2
  exit 1
fi
if ! grep -q '^rm -f container-id$' "$DOCKER_CALLS"; then
  echo "smoke.sh did not remove its container after failure" >&2
  exit 1
fi

CURL_PLAY_RESPONSE=success "$root/scripts/smoke.sh" >/dev/null

image_from_root=$(cd "$root" && "$root/scripts/dev.sh" --image)
image_from_other=$(cd "$tmp/other" && "$root/scripts/dev.sh" --image)
if [[ $image_from_root != "$image_from_other" ]]; then
  echo "dev.sh image differs by caller directory: $image_from_root vs $image_from_other" >&2
  exit 1
fi
echo "smoke/dev checks passed"
