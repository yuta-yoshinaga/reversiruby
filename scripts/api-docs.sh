#!/usr/bin/env bash
# Build the API documentation in _site/. A warning or a missing description fails.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
run() { "$root/scripts/dev.sh" env LANG=C.UTF-8 BUNDLE_GEMFILE=/opt/yard/Gemfile bundle exec "$@"; }

rm -rf "$root/_site"
run yard doc --no-cache --fail-on-warning --no-stats
run ruby scripts/api_docs_check.rb tmp/yardoc
