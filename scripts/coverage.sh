#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
exec "$root/scripts/dev.sh" env RUBYOPT=-r/myapp/scripts/coverage.rb bundle exec rails test "$@"
