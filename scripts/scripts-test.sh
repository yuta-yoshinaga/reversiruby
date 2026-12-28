#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
python3 -m unittest "$root/scripts/test_check_versions.py" "$root/scripts/test_version_issue.py" "$root/scripts/test_shared_page.py" "$root/scripts/test_shared_page_update.py"
"$root/scripts/dev.sh" ruby scripts/coverage_test.rb
bash "$root/scripts/smoke_dev_test.sh"
