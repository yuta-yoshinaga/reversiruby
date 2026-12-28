#!/usr/bin/env bash
# PreToolUse(Bash): reject empty commits and staged conflict markers.
set -uo pipefail
payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
python3 -I -B - "$cmd" "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/shell_segments.py" <<'PY'
import importlib.util, json, os, re, subprocess, sys
source, parser_path = sys.argv[1:]
def emit(obj): print(json.dumps(obj))
def deny(reason): emit({'hookSpecificOutput':{'hookEventName':'PreToolUse','permissionDecision':'deny','permissionDecisionReason':reason}})
spec=importlib.util.spec_from_file_location('shell_segments',parser_path)
module=importlib.util.module_from_spec(spec)
try:
    spec.loader.exec_module(module); segments=module.segments(source)
except Exception:
    print('{}'); sys.exit(0)
def git_args(words):
    i=0
    while i<len(words) and (words[i] in {'sudo','env','command','exec','nohup','time'} or ('=' in words[i] and not words[i].startswith('-'))): i+=1
    if i>=len(words) or os.path.basename(words[i])!='git': return None
    args=words[i+1:]; git_c=None; git_dir=None; work_tree=None
    while args and args[0].startswith('-'):
        opt=args[0]
        if opt=='-C' and len(args)>1:
            git_c=os.path.join(git_c or '',args[1]); args=args[2:]; continue
        if opt in {'--git-dir','--work-tree'} and len(args)>1:
            if opt=='--git-dir': git_dir=args[1]
            else: work_tree=args[1]
            args=args[2:]; continue
        if opt.startswith('--git-dir='): git_dir=opt.split('=',1)[1]
        elif opt.startswith('--work-tree='): work_tree=opt.split('=',1)[1]
        if opt in {'-c','--namespace','--exec-path'} and len(args)>1: args=args[2:]
        else: args=args[1:]
    return args, git_c, git_dir, work_tree
commits=[]; prior_mutator=False; cwd=os.getcwd()
mutators={'add','rm','mv','apply','cherry-pick','merge','rebase','reset','read-tree','checkout','restore'}
for words in segments:
    if not words: continue
    if os.path.basename(words[0])=='cd' and len(words)>1:
        dest=os.path.abspath(os.path.join(cwd,os.path.expanduser(words[1])))
        if os.path.isdir(dest): cwd=dest
        continue
    parsed=git_args(words)
    if not parsed: continue
    args, git_c, git_dir, work_tree=parsed
    if not args: continue
    op=args[0]
    if op in mutators: prior_mutator=True
    if op!='commit': continue
    commits.append((args[1:],git_c,git_dir,work_tree,prior_mutator,cwd))
if not commits: print('{}'); sys.exit(0)
# Analyze each commit command; any deny blocks the tool call.
hook_common=subprocess.run(['git','-c','core.fsmonitor=false','rev-parse','--git-common-dir'],cwd=os.getcwd(),stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
hook_repo=os.path.realpath(os.path.join(os.getcwd(),hook_common.stdout.strip())) if hook_common.returncode==0 else None
for a,git_c,git_dir,work_tree,mutated,base in commits:
    allow_empty=False; all_changes=False; pathspec=False; j=0; after=False
    while j<len(a):
        x=a[j]
        if x=='--': pathspec=bool(a[j+1:]); break
        if x in {'-a','--all','--amend','--allow-empty','--help','-h','--dry-run','--interactive','-p'}: allow_empty=True
        if x.startswith('-') and not x.startswith('--') and len(x)>1 and 'a' in x[1:]: allow_empty=True
        if x in {'-m','--message','-F','--file','--author','--date','--reuse-message','-C','--reedit-message','--fixup','--squash','--trailer','--cleanup','--strategy','-S','--gpg-sign'}:
            j+=2; continue
        if x.startswith('--message=') or x.startswith('--author=') or x.startswith('--date=') or x.startswith('--file='): j+=1; continue
        if not x.startswith('-'): pathspec=True
        j+=1
    root=os.path.abspath(os.path.join(base,git_c)) if git_c else base
    if not os.path.isdir(root): continue
    location=['git','-C',root]
    if git_dir:
        resolved_git_dir=os.path.abspath(os.path.join(root,git_dir))
        if not os.path.isdir(resolved_git_dir): continue
        location.append('--git-dir='+resolved_git_dir)
    if work_tree:
        resolved_work_tree=os.path.abspath(os.path.join(root,work_tree))
        if not os.path.isdir(resolved_work_tree): continue
        location.append('--work-tree='+resolved_work_tree)
    try:
        target_common=subprocess.run(location+['-c','core.fsmonitor=false','rev-parse','--git-common-dir'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
    except OSError:
        continue
    if target_common.returncode!=0: continue
    target_repo=os.path.realpath(os.path.join(root,target_common.stdout.strip()))
    if target_repo!=hook_repo: continue
    # Keep --git-dir: without it, git would read the configuration found at root.
    git=location+['-c','core.fsmonitor=false']
    if not allow_empty and not pathspec and not mutated:
        result=subprocess.run(git+['diff','--cached','--name-only','--no-textconv'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
        if result.returncode==0 and not result.stdout.strip():
            deny('Blocked: nothing is staged, so this commit would record zero changes. Check `git status` -- a `git add` that matched no paths is silent. Pass --allow-empty if an empty commit really is what you want.'); sys.exit(0)
    diff=git+['diff','--cached','--no-ext-diff','--no-textconv','--src-prefix=a/','--dst-prefix=b/','-U0']
    if allow_empty and ('-a' in a or '--all' in a or any(c.startswith('-') and not c.startswith('--') and 'a' in c[1:] for c in a)) or pathspec:
        diff=git+['diff','HEAD','--no-ext-diff','--no-textconv','--src-prefix=a/','--dst-prefix=b/','-U0']
    result=subprocess.run(diff,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
    if result.returncode==0:
        file=''; found=[]
        for line in result.stdout.splitlines():
            if line.startswith('+++ b/'): file=line[6:]
            elif re.match(r'^\+(<<<<<<<|>>>>>>>)[ \t]',line) and file not in found: found.append(file)
        if found:
            deny('Blocked: staged content contains merge conflict markers. Ruby syntax checks may catch these, but static files can reach users unnoticed. Resolve them in:\n'+'\n'.join(found)); sys.exit(0)
print('{}')
PY
