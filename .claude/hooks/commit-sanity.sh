#!/usr/bin/env bash
# PreToolUse(Bash): reject empty commits and staged conflict markers.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
case "$cmd" in git\ commit*) ;; *) echo '{}'; exit 0 ;; esac
allows_empty=0
case "$cmd" in *--amend*|*--allow-empty*) allows_empty=1 ;; esac
if [ -z "$(git diff --cached --name-only)" ] && [ "$allows_empty" -eq 0 ]; then
  jq -nc '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:"Blocked: nothing is staged, so this commit would record zero changes. Check `git status` -- a `git add` that matched no paths is silent. Pass --allow-empty if an empty commit really is what you want."}}'
  exit 0
fi
conflicted=$(git diff --cached -U0 | awk '/^\+\+\+ b\// { file = substr($0, 7); next } /^\+(<<<<<<<|>>>>>>>)[ \t]/ { if (!(file in seen)) { seen[file] = 1; print file } }')
if [ -n "$conflicted" ]; then
  jq -nc --arg files "$conflicted" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:("Blocked: staged content contains merge conflict markers. Ruby syntax checks may catch these, but static files can reach users unnoticed. Resolve them in:\n"+$files)}}'
  exit 0
fi
echo '{}'
