#!/usr/bin/env bash
set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
shopt -s nullglob
tests=("$root"/.claude/hooks/*.test.sh)
agents_tests=("$root"/.agents/hooks/*.test.sh)
if ((${#tests[@]} == 0)); then
  echo "no .claude hook tests found" >&2
  exit 1
fi
if ((${#agents_tests[@]} == 0)); then
  echo "no .agents hook tests found" >&2
  exit 1
fi
tests+=("${agents_tests[@]}")
failed=0
for test_file in "${tests[@]}"; do
  if ! bash "$test_file"; then
    echo "failed: ${test_file#"$root"/}" >&2
    failed=1
  fi
done
exit "$failed"
