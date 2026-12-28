#!/usr/bin/env bash
set -uo pipefail
command -v jq >/dev/null 2>&1 || { echo '{}'; exit 0; }
payload=$(cat)
if ! printf '%s' "$payload" | jq -e . >/dev/null 2>&1; then echo '{}'; exit 0; fi
tool=$(printf '%s' "$payload" | jq -r '.tool_name // ""' 2>/dev/null) || { echo '{}'; exit 0; }
path=$(printf '%s' "$payload" | jq -r '.tool_input.file_path // ""' 2>/dev/null) || { echo '{}'; exit 0; }
[[ "$path" == *_test.rb ]] || { echo '{}'; exit 0; }
case "$tool" in
  Edit) text=$(printf '%s' "$payload" | jq -r '.tool_input.new_string // ""' 2>/dev/null) || { echo '{}'; exit 0; } ;;
  MultiEdit) text=$(printf '%s' "$payload" | jq -r '[.tool_input.edits[]?.new_string // ""] | join("\n")' 2>/dev/null) || { echo '{}'; exit 0; } ;;
  Write) text=$(printf '%s' "$payload" | jq -r '.tool_input.content // ""' 2>/dev/null) || { echo '{}'; exit 0; } ;;
  *) echo '{}'; exit 0 ;;
esac
reason=$(printf '%s' "$text" | python3 -I -c 'import re,sys
lines=[s for s in sys.stdin.read().splitlines() if not re.match(r"^\s*#",s)]
assignments={}
for line_no,line in enumerate(lines):
 if re.match(r"^\s*(?:test\b.*\bdo\b|def\s+test_)",line):
  assignments={}
 for match in re.finditer(r"\b([A-Za-z_]\w*)\s*(\|\|=|&&=|(?<![=!<>~])=(?!=|>|~))\s*([^;]*?)(?=\s+end\b|;|$)",line):
  name,op,rhs=match.groups()
  assignments.setdefault(name,[]).append(((line_no,match.start()), op=="=" and re.fullmatch(r"\s*true\s*",rhs) is not None))
 for match in re.finditer(r"\bassert\s*(?:\(\s*)?true\b",line):
  tail=line[match.end():]
  if not re.match(r"\s*(?:==|=~|=>)",tail):
   print("assert true always passes; use assert_equal with an expected value to verify behavior."); sys.exit()
 for match in re.finditer(r"\bassert\s*(?:\(\s*)?([A-Za-z_]\w*)\b",line):
  name=match.group(1); tail=line[match.end():]
  if re.match(r"\s*(?:\.|::|==|=~|=>)",tail): continue
  prior=[valid for pos,valid in assignments.get(name,[]) if pos<(line_no,match.start())]
  if prior and all(prior):
   print("asserting a variable assigned only true before the assertion always passes; use assert_equal with an expected value to verify behavior."); sys.exit()
')
if [ -n "$reason" ]; then jq -nc --arg reason "$reason" '{decision:"block",reason:$reason}'; else echo '{}'; fi
