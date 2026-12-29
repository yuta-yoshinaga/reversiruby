#!/usr/bin/env bash
set -uo pipefail
payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
python3 -I -B - "$cmd" "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/shell_segments.py" <<'PY'
import importlib.util, json, os, sys
source, parser_path = sys.argv[1:]
reason = 'Blocked: bulk git add can include unrelated files or generated artifacts. Add specific paths instead.'
def deny():
    print(json.dumps({'hookSpecificOutput': {'hookEventName':'PreToolUse','permissionDecision':'deny','permissionDecisionReason':reason}}))
spec=importlib.util.spec_from_file_location('shell_segments',parser_path)
module=importlib.util.module_from_spec(spec)
try:
    spec.loader.exec_module(module)
    commands=module.commands(source, os.getcwd())
except Exception:
    print('{}'); sys.exit(0)
for name, words, cwd in commands:
    if name != 'git': continue
    _, op, args = module.git_call(words, cwd)
    if op != 'add': continue
    after_dash=False
    for arg in args:
        if arg=='--': after_dash=True; continue
        if arg in {'-A','--all','-u','--update'}: deny(); sys.exit(0)
        if arg.startswith('-') and not arg.startswith('--') and any(c in arg[1:] for c in 'Au'):
            deny(); sys.exit(0)
        if arg in {'.','./',':/','*'}: deny(); sys.exit(0)
print('{}')
PY
