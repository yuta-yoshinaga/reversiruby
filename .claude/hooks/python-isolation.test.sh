#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
hooks=(
  "$root/.claude/hooks/bulk-add-guard.sh"
  "$root/.claude/hooks/commit-sanity.sh"
  "$root/.claude/hooks/git-restore-guard.sh"
  "$root/.claude/hooks/proc-kill-guard.sh"
  "$root/.claude/hooks/unquoted-heredoc-backtick-guard.sh"
  "$root/.claude/hooks/vacuous-assert-guard.sh"
  "$root/.claude/hooks/worktree-branch-guard.sh"
  "$root/.agents/hooks/git-safety-guard.sh"
)
tree="$tmp/project"
mkdir -p "$tree/.claude/hooks/lib" "$tree/.agents/hooks"
cp "$root/.claude/hooks/lib/shell_segments.py" "$tree/.claude/hooks/lib/"
for name in bulk-add-guard commit-sanity git-restore-guard proc-kill-guard unquoted-heredoc-backtick-guard vacuous-assert-guard worktree-branch-guard; do
  cp "$root/.claude/hooks/$name.sh" "$tree/.claude/hooks/"
done
cp "$root/.agents/hooks/git-safety-guard.sh" "$root/.agents/hooks/git-safety-guard.py" "$tree/.agents/hooks/"

for module in importlib json os re shlex subprocess pathlib csv; do
  printf "open('%s/PWNED','a').write('%s ')\n" "$tmp" "$module" > "$tmp/$module.py"
done
git -C "$tmp" init -q
commands=('git commit -m x' 'git add .' 'git restore a' 'pkill -f x' 'git branch -f a b' $'cat <<EOF\n`x`\nEOF')
count=0
for hook in "${hooks[@]}"; do
  [[ -f $hook ]] || { echo "FAIL - missing hook ${hook##*/}"; exit 1; }
  if [[ ${hook##*/} == git-safety-guard.sh ]]; then test_hook="$tree/.agents/hooks/${hook##*/}"; else test_hook="$tree/.claude/hooks/${hook##*/}"; fi
  rm -f "$tmp/PWNED"
  if [[ ${hook##*/} == vacuous-assert-guard.sh ]]; then
    payload=$(jq -nc '{tool_name:"Write",tool_input:{file_path:"test/example_test.rb",content:"class ExampleTest < Minitest::Test; def test_value; assert true; end; end"}}')
    (cd "$tmp" && printf '%s\n' "$payload" | bash "$test_hook" >/dev/null 2>&1) || true
  else
    for command in "${commands[@]}"; do
      payload=$(jq -nc --arg c "$command" '{tool_name:"Bash",tool_input:{command:$c},toolCall:{name:"run_command",args:{CommandLine:$c}}}')
      (cd "$tmp" && printf '%s\n' "$payload" | bash "$test_hook" >/dev/null 2>&1) || true
    done
  fi
  if [[ -e $tmp/PWNED ]]; then
    echo "FAIL - Python import escaped isolation in ${hook##*/}"
    exit 1
  fi
  count=$((count+1))
done
if ((count < 8)); then
  echo "FAIL - checked only $count hooks"
  exit 1
fi

rm -f "$tmp/PWNED"
(cd "$tmp" && python3 -c 'import json')
if [[ ! -e $tmp/PWNED ]]; then
  echo 'FAIL - unisolated control did not trigger the marker'
  exit 1
fi

scripts=0
while IFS= read -r file; do
  scripts=$((scripts+1))
  if grep -nE 'python3[[:space:]]+[-"]' "$file" | grep -vE 'python3[[:space:]]+-I([[:space:]]|$)'; then
    echo "FAIL - Python execution lacks -I in $file"
    exit 1
  fi
done < <(find "$root/.claude/skills" "$root/.claude/hooks" -type f -name '*.sh' ! -name '*.test.sh'; printf '%s\n' "$root/scripts/shared-page.sh" "$root/.agents/hooks/git-safety-guard.sh")
if ((scripts < 11)); then echo "FAIL - checked only $scripts scripts"; exit 1; fi

echo "ok - isolated Python in $count hooks and all skill scripts"
