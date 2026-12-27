#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
"$root/scripts/migrate.sh"
exec "$root/scripts/dev.sh" env RUBYOPT=-r/myapp/scripts/coverage.rb bundle exec rails test "$@"
