#!/usr/bin/env bash
set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
names=(lint scripts-test hooks-test coverage api-docs smoke)
commands=(lint.sh scripts-test.sh hooks-test.sh coverage.sh api-docs.sh smoke.sh)
statuses=()
for index in "${!names[@]}"; do
  name=${names[$index]}
  script=${commands[$index]}
  echo "==> $name"
  if "$root/scripts/$script"; then
    statuses+=(0)
  else
    status=$?
    statuses+=("$status")
  fi
done
echo "==> Results"
failed=0
for index in "${!names[@]}"; do
  if [[ ${statuses[$index]} -eq 0 ]]; then
    printf 'PASS %s\n' "${names[$index]}"
  else
    printf 'FAIL %s (exit %s)\n' "${names[$index]}" "${statuses[$index]}"
    failed=1
  fi
done
exit "$failed"
