#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
"$root/scripts/migrate.sh"
exec "$root/scripts/dev.sh" bundle exec rails test "$@"
