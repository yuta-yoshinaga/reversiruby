#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if ! command -v docker >/dev/null 2>&1; then
  echo "docker is required" >&2
  exit 2
fi
files=("$root/docker/dev/Dockerfile" "$root/Gemfile" "$root/Gemfile.lock" "$root"/docker/dev/lint/* "$root"/docker/dev/yard/*)
hash=$(cat "${files[@]}" | sha256sum | cut -c1-12)
image="reversiruby-dev:$hash"

build_image() {
  docker build -f "$root/docker/dev/Dockerfile" --tag "$image" "$root" >&2
}

if [[ ${1:-} == --image ]]; then
  if ! docker image inspect "$image" >/dev/null 2>&1; then build_image; fi
  printf '%s\n' "$image"
  exit 0
fi
if [[ $# -eq 0 ]]; then echo "usage: scripts/dev.sh <command...>" >&2; exit 2; fi
if ! docker image inspect "$image" >/dev/null 2>&1; then build_image; fi
exec docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e RAILS_ENV=test -e RUBY_YJIT_ENABLE=1 -v "$root:/myapp" -w /myapp "$image" "$@"
