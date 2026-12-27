#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
"$root/scripts/dev.sh" env BUNDLE_GEMFILE=/opt/lint/Gemfile bundle exec rubocop --cache false "$@"
