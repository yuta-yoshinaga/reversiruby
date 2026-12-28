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
    commands=module.segments(source)
except Exception:
    print('{}'); sys.exit(0)
for words in commands:
    i=0
    while i<len(words) and (words[i] in {'sudo','env','command','exec','nohup','time'} or ('=' in words[i] and not words[i].startswith('-'))): i+=1
    if i>=len(words) or os.path.basename(words[i])!='git': continue
    args=words[i+1:]
    while args and args[0].startswith('-'):
        opt=args[0]
        if opt in {'-C','-c','--git-dir','--work-tree','--namespace','--exec-path'} and len(args)>1: args=args[2:]
        else: args=args[1:]
    if not args or args[0]!='add': continue
    args=args[1:]
    after_dash=False
    for arg in args:
        if arg=='--': after_dash=True; continue
        if arg in {'-A','--all','-u','--update'}: deny(); sys.exit(0)
        if arg.startswith('-') and not arg.startswith('--') and any(c in arg[1:] for c in 'Au'):
            deny(); sys.exit(0)
        if arg in {'.','./',':/','*'}: deny(); sys.exit(0)
print('{}')
PY
