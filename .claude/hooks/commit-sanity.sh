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
    spec.loader.exec_module(module); commands=module.commands(source, os.getcwd())
except Exception:
    print('{}'); sys.exit(0)

def git_options(words):
    git_dir=work_tree=None; i=0
    while i<len(words) and words[i].startswith('-'):
        opt=words[i]
        if opt in {'--git-dir','--work-tree'} and i+1<len(words):
            if opt=='--git-dir': git_dir=words[i+1]
            else: work_tree=words[i+1]
            i+=2; continue
        if opt.startswith('--git-dir='): git_dir=opt.split('=',1)[1]
        elif opt.startswith('--work-tree='): work_tree=opt.split('=',1)[1]
        # git_call follows -C.
        if opt in {'-C','-c','--namespace','--exec-path','--super-prefix'} and i+1<len(words): i+=2
        else: i+=1
    return git_dir, work_tree

mutators={'add','rm','mv','apply','cherry-pick','merge','rebase','reset','read-tree','checkout','restore'}
# commands() puts what runs inside "$(...)" last, so its place says nothing about the order.
# Ask for those texts, and do not claim that a commit is empty when one of them changes the index.
texts=[]; module._lex(source,texts)
substitution_mutator=any(name=='git' and module.git_call(words,cwd)[1] in mutators
                         for text in texts for name,words,cwd in module.commands(text,os.getcwd()))
parsed=[]
seen=set()
for name, words, cwd in commands:
    if name!='git': continue
    location, op, args=module.git_call(words,cwd)
    git_dir,work_tree=git_options(words)
    key=(tuple(words),location)
    if key in seen: continue
    seen.add(key)
    parsed.append((location,op,args,git_dir,work_tree))
commits=[]
prior_mutator=False
for index,(location,op,args,git_dir,work_tree) in enumerate(parsed):
    if op in mutators: prior_mutator=True
    if op=='commit': commits.append((index,location,args,git_dir,work_tree,prior_mutator))
if not commits: print('{}'); sys.exit(0)
hook_common=subprocess.run(['git','-c','core.fsmonitor=false','rev-parse','--git-common-dir'],cwd=os.getcwd(),stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
hook_repo=os.path.realpath(os.path.join(os.getcwd(),hook_common.stdout.strip())) if hook_common.returncode==0 else None
for index,root,a,git_dir,work_tree,mutated in commits:
    allow_empty=False; pathspec=False; j=0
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
    if substitution_mutator: mutated=True
    if not os.path.isdir(root): continue
    location_args=['git','-C',root]
    if git_dir:
        resolved=os.path.abspath(os.path.join(root,git_dir))
        if not os.path.isdir(resolved): continue
        location_args.append('--git-dir='+resolved)
    if work_tree:
        resolved=os.path.abspath(os.path.join(root,work_tree))
        if not os.path.isdir(resolved): continue
        location_args.append('--work-tree='+resolved)
    try: target_common=subprocess.run(location_args+['-c','core.fsmonitor=false','rev-parse','--git-common-dir'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
    except OSError: continue
    if target_common.returncode!=0: continue
    target_repo=os.path.realpath(os.path.join(root,target_common.stdout.strip()))
    if target_repo!=hook_repo: continue
    git=location_args+['-c','core.fsmonitor=false']
    if not allow_empty and not pathspec and not mutated:
        result=subprocess.run(git+['diff','--cached','--name-only','--no-textconv'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True)
        if result.returncode==0 and not result.stdout.strip():
            deny('Blocked: nothing is staged, so this commit would record zero changes. Check `git status` -- a `git add` that matched no paths is silent. Pass --allow-empty if an empty commit really is what you want.'); sys.exit(0)
    diff=git+['diff','--cached','--no-ext-diff','--no-textconv','--src-prefix=a/','--dst-prefix=b/','-U0']
    if (allow_empty and ('-a' in a or '--all' in a or any(c.startswith('-') and not c.startswith('--') and 'a' in c[1:] for c in a))) or pathspec:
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
