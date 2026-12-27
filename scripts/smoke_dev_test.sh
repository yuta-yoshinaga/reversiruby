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
  run) printf '%s\n' "$*" >>"$DOCKER_RUNS"; printf 'container-id\n' ;;
  port) printf '127.0.0.1:43210\n' ;;
  logs) printf '%s\n' "$*" >>"$DOCKER_CALLS" ;;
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

export PATH="$tmp/bin:$PATH" DOCKER_CALLS="$tmp/docker.calls" DOCKER_RUNS="$tmp/docker.runs"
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

: >"$DOCKER_CALLS"
: >"$DOCKER_RUNS"
CURL_PLAY_RESPONSE=success "$root/scripts/smoke-image.sh" deploy-test >/dev/null
grep -q -- '-p 127.0.0.1::10000 -e PORT=10000 deploy-test' "$DOCKER_RUNS" || {
  echo "smoke-image.sh did not start the image with the deploy port" >&2
  exit 1
}
if grep -q -- '-v ' "$DOCKER_RUNS" || grep -q -- ' -u ' "$DOCKER_RUNS"; then
  echo "smoke-image.sh mounted the repository or changed the container user" >&2
  exit 1
fi
grep -q '^rm -f container-id$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not remove its container after success" >&2
  exit 1
}

: >"$DOCKER_CALLS"
set +e
CURL_PLAY_RESPONSE=failure "$root/scripts/smoke-image.sh" deploy-test >"$tmp/image-failure.out" 2>&1
image_failure_status=$?
set -e
if [[ $image_failure_status -eq 0 ]]; then
  echo "smoke-image.sh accepted a failed reversiPlay response" >&2
  exit 1
fi
grep -q '^logs container-id$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not print container logs after failure" >&2
  exit 1
}
grep -q '^rm -f container-id$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not remove its container after failure" >&2
  exit 1
}

image_from_root=$(cd "$root" && "$root/scripts/dev.sh" --image)
image_from_other=$(cd "$tmp/other" && "$root/scripts/dev.sh" --image)
if [[ $image_from_root != "$image_from_other" ]]; then
  echo "dev.sh image differs by caller directory: $image_from_root vs $image_from_other" >&2
  exit 1
fi
echo "smoke/dev checks passed"
