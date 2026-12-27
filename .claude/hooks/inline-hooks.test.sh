#!/usr/bin/env bash
# Exercise inline settings hooks and verify referenced hook files are registered.
set -u
cd "$(dirname "$0")/../.." || exit 1
[ -f .claude/settings.json ] || { echo 'FAIL no .claude/settings.json'; exit 1; }
command -v jq >/dev/null 2>&1 || { echo 'FAIL jq is not installed'; exit 1; }
python3 - <<'PY'
import json, pathlib, re, subprocess, sys
settings=json.load(open('.claude/settings.json',encoding='utf-8'))
inline=[(ev,h['command']) for ev,arr in settings.get('hooks',{}).items() for g in arr for h in g.get('hooks',[]) if '.claude/hooks/' not in h.get('command','')]
if not inline:
 print('FAIL no inline hooks found'); sys.exit(1)
fail=0
registered='\n'.join(h.get('command','') for arr in settings['hooks'].values() for g in arr for h in g.get('hooks',[]))
for path in re.findall(r'\.claude/hooks/([A-Za-z0-9_.-]+\.sh)',registered):
 if not pathlib.Path('.claude/hooks',path).is_file(): print('FAIL missing referenced hook '+path); fail=1
for p in pathlib.Path('.claude/hooks').glob('*-guard.sh'):
 if p.name not in registered: print('FAIL guard is not registered '+p.name); fail=1
if 'commit-sanity.sh' not in registered: print('FAIL commit-sanity.sh is not registered'); fail=1
bulk=[c for _,c in inline if 'git add' in c]
if len(bulk)!=1: print(f'FAIL expected one bulk-add inline hook, found {len(bulk)}'); fail=1
else:
 for cmd,expect in [('git add -A','deny'),('git add .','deny'),('git add --all','deny'),('git add app/models/Reversi.rb','pass'),('git add .gitignore','pass')]:
  blob=json.dumps({'tool_input':{'command':cmd}})
  r=subprocess.run(['bash','-c',bulk[0]],input=blob,text=True,capture_output=True,timeout=10)
  try: denied=json.loads(r.stdout).get('hookSpecificOutput',{}).get('permissionDecision')=='deny'
  except Exception: denied=False
  got='deny' if denied else 'pass'
  if got!=expect or r.returncode: print(f'FAIL bulk-add {cmd}: expected {expect}, got {got} rc={r.returncode} out={r.stdout!r}'); fail=1
  else: print(f'  ok    bulk-add {cmd}: {got}')
if fail==0: print(f'  ok    {len(inline)} inline hooks; hook files exist and are registered')
sys.exit(fail)
PY
exit $?
