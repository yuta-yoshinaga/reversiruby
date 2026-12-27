#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
python3 -B - <<'PY'
import json, pathlib, re, subprocess, sys
settings=json.load(open('.claude/settings.json',encoding='utf-8'))
entries=[(event,h) for event,groups in settings.get('hooks',{}).items() for group in groups for h in group.get('hooks',[])]
if not entries: print('FAIL no registered hooks'); sys.exit(1)
registered='\n'.join(h.get('command','') for _,h in entries)
paths=re.findall(r'\.claude/hooks/([A-Za-z0-9_.-]+\.sh)',registered)
fail=0
for path in paths:
    if not pathlib.Path('.claude/hooks',path).is_file(): print('FAIL missing hook '+path); fail=1
for path in list(pathlib.Path('.claude/hooks').glob('*-guard.sh'))+[pathlib.Path('.claude/hooks/commit-sanity.sh')]:
    if path.name not in registered: print('FAIL unregistered hook '+path.name); fail=1
payload=json.dumps({'tool_input':{'command':'echo hi'}})
for event,h in entries:
    r=subprocess.run(['bash','-c',h['command']],input=payload,text=True,capture_output=True,timeout=15,env={**__import__('os').environ,'CLAUDE_PROJECT_DIR':str(pathlib.Path.cwd())})
    try: result=json.loads(r.stdout)
    except Exception: result=None
    if r.returncode or not isinstance(result,dict) or result!={}: print(f"FAIL hook command rc={r.returncode} output={r.stdout!r} stderr={r.stderr!r}"); fail=1
    else: print('  ok    registered hook command')
if not fail: print(f'  ok    {len(entries)} hook commands; targets exist and are registered')
sys.exit(fail)
PY
