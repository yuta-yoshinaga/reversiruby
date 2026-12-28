#!/usr/bin/env bash
# Exercise the read-only skill scripts using local stubs.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
check() { local name=$1 expected=$2; shift 2; local rc=0; "$@" >"$TMP/out" 2>&1 || rc=$?; if [ "$rc" = "$expected" ]; then echo "ok - $name"; PASS=$((PASS+1)); else echo "FAIL - $name expected $expected got $rc"; cat "$TMP/out"; FAIL=$((FAIL+1)); fi; }
check_line() { local label=$1; if grep -Eq "^${label}:" "$TMP/out"; then echo "ok - verdict $label"; PASS=$((PASS+1)); else echo "FAIL - expected verdict $label"; cat "$TMP/out"; FAIL=$((FAIL+1)); fi; }
repo="$TMP/repo"; mkdir -p "$repo/.claude/skills/land-pr/scripts" "$repo/.claude/skills/mutation-proof/scripts" "$TMP/bin"
cp "$ROOT/.claude/skills/land-pr/scripts/merge-gate.sh" "$repo/.claude/skills/land-pr/scripts/"
cp "$ROOT/.claude/skills/mutation-proof/scripts/mutate.sh" "$repo/.claude/skills/mutation-proof/scripts/"
merge="$repo/.claude/skills/land-pr/scripts/merge-gate.sh"; mutate="$repo/.claude/skills/mutation-proof/scripts/mutate.sh"
cat > "$TMP/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
[[ ${GH_MODE:-} == ghfail ]] && exit 7
if [[ "$1 $2" == 'pr view' ]]; then
 if [[ "$*" == *headRefOid* ]]; then printf -v json '{"headRefOid":"%s"}' "${GH_SHA:-abc123}"
 elif [[ "$*" == *comments* ]]; then json='{"comments":[]}'
 elif [[ "$*" == *reviews* ]]; then json='{"reviews":[]}'
 else json='{}'; fi
 expr=; while (($#)); do if [[ $1 == --jq ]]; then expr=$2; shift 2; else shift; fi; done
 if [[ -n $expr ]]; then printf '%s\n' "$json" | jq -r "$expr"; else printf '%s\n' "$json"; fi
elif [[ "$1 $2" == 'pr checks' ]]; then
 case ${GH_MODE:-green} in
 pending) echo '[{"bucket":"pending","name":"wait"},{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Deploy Image"},{"bucket":"pass","name":"Shared Page"}]' ;;
 failing) echo '[{"bucket":"fail","name":"bad"},{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Deploy Image"},{"bucket":"pass","name":"Shared Page"}]' ;;
 cancel) echo '[{"bucket":"cancel","name":"stopped"},{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Deploy Image"},{"bucket":"pass","name":"Shared Page"}]' ;;
 missing) echo '[{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Deploy Image"},{"bucket":"pass","name":"Shared Page"}]' ;;
 deploy_missing) echo '[{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Shared Page"}]' ;;
 shared_page_missing) echo '[{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Deploy Image"}]' ;;
 *) echo '[{"bucket":"pass","name":"Hook Tests"},{"bucket":"pass","name":"Rails Checks"},{"bucket":"pass","name":"Deploy Image"},{"bucket":"pass","name":"Shared Page"}]' ;;
 esac
elif [[ "$1" == api ]]; then json='[{"path":"src/a.rb","line":17,"user":{"login":"reviewer"},"body":"note"}]'; expr=; while (($#)); do if [[ $1 == --jq ]]; then expr=$2; shift 2; else shift; fi; done; printf '%s\n' "$json" | jq -r "$expr"; fi
GH
chmod +x "$TMP/bin/gh"; export PATH="$TMP/bin:$PATH"
check 'merge gate all green required checks pass' 0 env GH_MODE=green GH_SHA=abc123 bash "$merge" 12 abc123
grep -Fxq '  inline: src/a.rb:17 reviewer' "$TMP/out" && { echo 'ok - inline comment rendered'; PASS=$((PASS+1)); } || { echo 'FAIL - inline comment missing'; FAIL=$((FAIL+1)); }
check 'merge gate pending blocks' 1 env GH_MODE=pending GH_SHA=abc123 bash "$merge" 12 abc123
check 'merge gate failing blocks' 1 env GH_MODE=failing GH_SHA=abc123 bash "$merge" 12 abc123
check 'merge gate cancelled blocks' 1 env GH_MODE=cancel GH_SHA=abc123 bash "$merge" 12 abc123
check 'merge gate required check missing or pending blocks' 1 env GH_MODE=missing GH_SHA=abc123 bash "$merge" 12 abc123
grep -Fq 'Rails Checks' "$TMP/out" && { echo 'ok - missing required name shown'; PASS=$((PASS+1)); } || { echo 'FAIL - missing required name not shown'; FAIL=$((FAIL+1)); }
check 'merge gate missing Deploy Image blocks' 1 env GH_MODE=deploy_missing GH_SHA=abc123 bash "$merge" 12 abc123
grep -Fq 'Deploy Image' "$TMP/out" && { echo 'ok - missing Deploy Image shown'; PASS=$((PASS+1)); } || { echo 'FAIL - missing Deploy Image not shown'; FAIL=$((FAIL+1)); }
check 'merge gate missing Shared Page blocks' 1 env GH_MODE=shared_page_missing GH_SHA=abc123 bash "$merge" 12 abc123
grep -Fq 'Shared Page' "$TMP/out" && { echo 'ok - missing Shared Page shown'; PASS=$((PASS+1)); } || { echo 'FAIL - missing Shared Page not shown'; FAIL=$((FAIL+1)); }
check 'merge gate head mismatch blocks' 1 env GH_MODE=green GH_SHA=other bash "$merge" 12 abc123
check 'merge gate gh failure blocks' 1 env GH_MODE=ghfail bash "$merge" 12 abc123
printf 'OLD\r\nKEEP\r\n' > "$TMP/crlf.rb"
cat > "$TMP/proven.sh" <<'CMD'
#!/usr/bin/env bash
python3 - "$1" <<'PY'
from pathlib import Path
import sys
b=Path(sys.argv[1]).read_bytes()
if b != b'NEW\r\nKEEP\r\n':
 print('1 runs, 1 assertions, 0 failures, 0 errors, 0 skips'); exit(0)
print('1 runs, 1 assertions, 1 failures, 0 errors, 0 skips'); exit(1)
PY
CMD
chmod +x "$TMP/proven.sh"
check 'mutation PROVEN with Minitest failures' 0 bash "$mutate" "$TMP/crlf.rb" OLD NEW -- "$TMP/proven.sh" "$TMP/crlf.rb"
check_line PROVEN
python3 - "$TMP/crlf.rb" <<'PY'
from pathlib import Path
import sys
assert Path(sys.argv[1]).read_bytes()==b'OLD\r\nKEEP\r\n'
PY
echo 'ok - CRLF bytes restored after PROVEN'; PASS=$((PASS+1))
check 'mutation NOT PROVEN' 1 bash "$mutate" "$TMP/crlf.rb" OLD NEW -- bash -c 'echo "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips"'
check_line 'NOT PROVEN'
check 'mutation BROKEN BASELINE' 1 bash "$mutate" "$TMP/crlf.rb" OLD NEW -- bash -c 'if grep -q NEW "$1"; then echo "1 runs, 1 assertions, 1 failures, 0 errors, 0 skips"; exit 1; else echo "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips"; exit 1; fi' _ "$TMP/crlf.rb"
check_line 'BROKEN BASELINE'
check 'mutation INCONCLUSIVE no summary' 1 bash "$mutate" "$TMP/crlf.rb" OLD NEW -- bash -c 'if grep -q NEW "$1"; then echo start-failed; exit 2; else echo "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips"; exit 0; fi' _ "$TMP/crlf.rb"
check_line INCONCLUSIVE
check 'mutation zero runs is INCONCLUSIVE' 1 bash "$mutate" "$TMP/crlf.rb" OLD NEW -- bash -c 'if grep -q NEW "$1"; then echo "0 runs, 0 assertions, 0 failures, 0 errors, 0 skips"; exit 1; else echo "1 runs, 1 assertions, 0 failures, 0 errors, 0 skips"; exit 0; fi' _ "$TMP/crlf.rb"
check_line INCONCLUSIVE
printf 'DUP DUP\r\n' > "$TMP/duplicate.rb"
check 'mutation duplicate literal aborts' 3 bash "$mutate" "$TMP/duplicate.rb" DUP NEW -- true
if python3 - "$TMP/duplicate.rb" <<'PY'
from pathlib import Path
import sys
raise SystemExit(0 if Path(sys.argv[1]).read_bytes()==b'DUP DUP\r\n' else 1)
PY
then echo 'ok - duplicate file unchanged after abort'; PASS=$((PASS+1)); else echo 'FAIL - duplicate abort changed bytes'; FAIL=$((FAIL+1)); fi
printf 'KEEP\r\n' > "$TMP/absent.rb"
check 'mutation absent literal aborts' 3 bash "$mutate" "$TMP/absent.rb" OLD NEW -- true
python3 - "$TMP/absent.rb" <<'PY'
from pathlib import Path
import sys
assert Path(sys.argv[1]).read_bytes()==b'KEEP\r\n'
PY
echo 'ok - absent literal leaves file unchanged'; PASS=$((PASS+1))
# The first mutated invocation must change exactly OLD and leave CRLF and every other byte intact.
printf 'OLD\r\nKEEP\r\n' > "$TMP/observed.rb"
cat > "$TMP/observe.sh" <<'CMD'
#!/usr/bin/env bash
if grep -q NEW "$1"; then
 python3 - "$1" <<'PY'
from pathlib import Path
import sys
assert Path(sys.argv[1]).read_bytes()==b'NEW\r\nKEEP\r\n'
PY
 echo '1 runs, 1 assertions, 1 failures, 0 errors, 0 skips'; exit 1
else echo '1 runs, 1 assertions, 0 failures, 0 errors, 0 skips'; fi
CMD
chmod +x "$TMP/observe.sh"
check 'CRLF mutation changes only target literal' 0 bash "$mutate" "$TMP/observed.rb" OLD NEW -- "$TMP/observe.sh" "$TMP/observed.rb"
[ "$FAIL" -eq 0 ] || exit 1
echo "$PASS passed, $FAIL failed"
