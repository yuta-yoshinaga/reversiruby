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
run block 'empty commit through bash -c' "bash -c 'git commit -m x'"
run block 'empty commit through timeout' 'timeout 5 git commit -m x'
run block 'empty commit with attached redirection' 'git commit -m x>/dev/null'
run block 'empty commit with heredoc command substitution' $'git commit -m "$(cat <<\'M\'\nbody\nM\n)"'
run pass 'amend with empty index' 'git commit --amend --no-edit'
run pass 'allow empty explicitly' 'git commit --allow-empty -m x'
printf 'valid ruby\n' > clean.rb; printf 'Heading\n=======\n' > heading.md; git add clean.rb heading.md
run pass 'clean staged content' 'git commit -m x'
run pass 'heredoc command substitution with staged content' $'git commit -m "$(cat <<\'M\'\nbody\nM\n)"'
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
run pass 'index mutation in command substitution before commit' 'x="$(git add a)"; git commit -m x'
run block 'index mutation after commit does not count' 'git commit -m x; git add a'
run block 'message that mentions git add' $'git commit -m "$(cat <<\'M\'\nfix: git add bug\nM\n)"'
run block 'message printed by echo that mentions git add' 'git commit -m "$(echo fix: git add handling)"'
run block 'comment that mentions git add' 'git commit -m x # $(git add a)'

# A foreign repository's fsmonitor must never run during pre-commit inspection.
OTHER="$TMP/other"; mkdir -p "$OTHER"; git -C "$OTHER" init -q
git -C "$OTHER" config user.email t@example.com
git -C "$OTHER" config user.name test
MARKER="$TMP/fsmonitor-ran"; WATCHER="$TMP/fsmonitor.sh"
printf '#!/bin/sh\ntouch "%s"\n' "$MARKER" > "$WATCHER"; chmod +x "$WATCHER"
printf 'foreign\n' > "$OTHER/foreign.txt"; git -C "$OTHER" add foreign.txt
printf '<<<<<<< HEAD\nforeign\n>>>>>>> side\n' > "$OTHER/conflict.rb"; git -C "$OTHER" add conflict.rb
git -C "$OTHER" config core.fsmonitor "$WATCHER"
run pass 'foreign git -C commit is skipped without fsmonitor' "git -C '$OTHER' commit -m x"
run pass 'foreign cd commit is skipped without fsmonitor' "cd '$OTHER' && git commit -m x"
run pass 'foreign git-dir commit is skipped without fsmonitor' "git --git-dir='$OTHER/.git' --work-tree='$OTHER' commit -m x"
run pass 'foreign split git-dir commit is skipped without fsmonitor' "git --git-dir '$OTHER/.git' --work-tree '$OTHER' commit -m x"
run pass 'foreign work-tree commit is skipped without fsmonitor' "cd '$OTHER' && git --work-tree='$OTHER' commit -m x"
run pass 'foreign git-dir after git -C . is skipped' "git -C . --git-dir='$OTHER/.git' commit -m x"
run block 'own git-dir after a foreign git -C is checked' "git -C '$OTHER' --git-dir='$TMP/.git' --work-tree='$TMP' commit -m x"
run pass 'foreign git-dir relative to git -C is skipped' "git -C '$OTHER' --git-dir .git --work-tree . commit -m x"
if [ -e "$MARKER" ]; then echo '  FAIL  hook ran foreign repository fsmonitor'; fail=1; else echo '  ok    hook left foreign fsmonitor untouched'; fi
# The control proves the marker is live.
git -C "$OTHER" status >/dev/null
if [ -e "$MARKER" ]; then echo '  ok    direct foreign git status runs fsmonitor'; else echo '  FAIL  foreign fsmonitor control did not run'; fail=1; fi
rm -f "$MARKER"
# Foreign staged conflicts are outside this hook's repository and are ignored.
run pass 'foreign conflict markers are ignored' "git -C '$OTHER' commit -m x"
# The git directory is ours, but the files and the configuration at -C are not.
git -C "$OTHER" -c core.fsmonitor=false commit -qm foreign
printf '*.txt filter=evil\n' > "$OTHER/.gitattributes"
git -C "$OTHER" config filter.evil.clean "$WATCHER; cat"
printf 'changed\n' > "$OTHER/foreign.txt"; printf 'ours\n' > foreign.txt
git add foreign.txt; git -c user.email=t@example.com -c user.name=test commit -qm foreign
run pass 'own git-dir with a foreign directory' "git -C '$OTHER' --git-dir='$TMP/.git' commit -a -m x"
if [ -e "$MARKER" ]; then echo '  FAIL  hook ran foreign filter'; fail=1; else echo '  ok    hook left foreign filter untouched'; fi
git -C "$OTHER" -c core.fsmonitor=false add foreign.txt
if [ -e "$MARKER" ]; then echo '  ok    direct foreign git add runs the filter'; else echo '  FAIL  foreign filter control did not run'; fail=1; fi
# A later local commit still gets checked in the same tool call.
run block 'local empty commit after foreign commit is checked' "git -C '$OTHER' commit -m x; git commit -m x"
# Linked worktrees share git-common-dir and remain subject to the rule.
WORKTREE="$TMP/linked"; printf 'baseline\n' > baseline.txt; git add baseline.txt; git -c user.email=t@example.com -c user.name=test commit -qm baseline
git worktree add -q --detach "$WORKTREE" HEAD
run block 'linked worktree empty commit is checked' "git -C '$WORKTREE' commit -m x"

git worktree remove -f "$WORKTREE"
rm -rf "$OTHER"
exit "$fail"
