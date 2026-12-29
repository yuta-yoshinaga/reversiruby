#!/usr/bin/env bash
set -uo pipefail
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/bulk-add-guard.sh"
fail=0
run() {
  local expect=$1 desc=$2 cmd=$3 out blocked=pass
  out=$(printf '{"tool_input":{"command":%s}}' "$(printf '%s' "$cmd" | jq -Rs .)" | bash "$HOOK")
  printf '%s' "$out" | grep -q '"permissionDecision": *"deny"' && blocked=deny
  if [ "$blocked" = "$expect" ]; then echo "  ok    $desc ($expect)"; else echo "  FAIL  $desc expected $expect: $out"; fail=1; fi
}
echo 'bulk-add-guard:'
for cmd in 'git add -A' 'git add --all' 'git add -u' 'git add --update' 'git add -Av' 'git add .' 'git add ./ ' 'git add :/' 'git add "*"' 'git add *' 'git add .;ls' 'git add .&& ls' 'git add -- .' 'git add -v .' 'git -C /x add -A'; do run deny "$cmd" "$cmd"; done
for cmd in "bash -c 'git add .'" 'timeout 5 git add -A' 'git add .>/dev/null' 'out="$(git add -A 2>&1)"' '(cd d && git add .)'; do run deny "$cmd" "$cmd"; done
for cmd in "bash -c 'git add a.rb'" "bash script.sh -c 'git add .'" 'echo "$(git status)"'; do run pass "$cmd" "$cmd"; done
for cmd in 'git add ./a.rb' 'git add .gitignore' 'git add app/models/Reversi.rb' 'git add -- a.rb' 'git add -p a.rb' 'git commit -m "docs: never use git add -A here"' "echo 'git add .'" 'git add --help' "cat > note.txt <<'EOF'
git add .
EOF"; do run pass "$cmd" "$cmd"; done
exit "$fail"
