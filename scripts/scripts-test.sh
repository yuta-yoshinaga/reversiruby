#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
"$root/scripts/dev.sh" ruby scripts/coverage_test.rb
bash "$root/scripts/smoke_dev_test.sh"
