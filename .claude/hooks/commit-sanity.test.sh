#!/usr/bin/env bash
set -uo pipefail
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/commit-sanity.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cd "$TMP" || exit 1
git init -q .; git config user.email t@example.com; git config user.name test
fail=0
run() {
  local expect=$1 desc=$2 cmd=$3 out blocked=pass
  out=$(printf '{"tool_input":{"command":%s}}' "$(printf '%s' "$cmd" | jq -Rs .)" | bash "$HOOK")
  printf '%s' "$out" | grep -q '"permissionDecision": *"deny"' && blocked=block
  if [ "$blocked" = "$expect" ]; then echo "  ok    $desc ($expect)"; else echo "  FAIL  $desc expected $expect: $out"; fail=1; fi
}
echo 'commit-sanity:'
run pass 'other command' 'git status'
run block 'empty commit' 'git commit -m x'
run pass 'amend with empty index' 'git commit --amend --no-edit'
run pass 'allow empty explicitly' 'git commit --allow-empty -m x'
printf 'valid ruby\n' > clean.rb; printf 'Heading\n=======\n' > heading.md; git add clean.rb heading.md
run pass 'clean staged content' 'git commit -m x'
printf '<<<<<<< HEAD\nvalid\n=======\nother\n>>>>>>> branch\n' > conflict.rb; git add conflict.rb
run block 'staged conflict markers' 'git commit -m x'
git rm --cached -q conflict.rb clean.rb heading.md
mkdir -p dir
run block 'status then empty commit' 'git status && git commit -m x'
run block 'cd then empty commit' 'cd dir && git commit -m x'
run block 'git config option before commit' 'git -c a=b commit -m x'
run block 'git -C before commit' 'git -C dir commit -m x'
run pass 'quoted mention' 'echo "git commit -m x"'
run pass 'heredoc mention' "cat <<'EOF'\ngit commit -m x\nEOF"
run pass 'allow all short' 'git commit -a -m x'
run pass 'allow all long' 'git commit --all -m x'
run pass 'pathspec' 'git commit -- file.rb'
run pass 'help' 'git commit --help'
run pass 'short help' 'git commit -h'
run pass 'dry run' 'git commit --dry-run'
run pass 'interactive' 'git commit --interactive'
run pass 'patch mode' 'git commit -p'
run pass 'preceding index mutation' 'git add x && git commit -m x'

exit "$fail"
