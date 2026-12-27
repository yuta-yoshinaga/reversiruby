#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if ! "$root/scripts/dev.sh" bundle exec rails db:migrate >"$log" 2>&1; then
  cat "$log" >&2
  exit 1
fi
