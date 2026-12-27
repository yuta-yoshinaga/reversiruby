#!/usr/bin/env bash
set -uo pipefail
HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/vacuous-assert-guard.sh"
fail=0
run() {
  local expect=$1 tool=$2 path=$3 field=$4 text=$5 desc=$6 out blocked=pass
  out=$(jq -nc --arg tool "$tool" --arg path "$path" --arg field "$field" --arg text "$text" '{tool_name:$tool,tool_input:({file_path:$path} + (if $field == "edits" then {edits:[{new_string:$text}]} else {($field):$text} end))}' | bash "$HOOK")
  printf '%s' "$out" | grep -q '"decision":"block"' && blocked=block
  if [ "$blocked" = "$expect" ]; then echo "  ok    $desc ($expect)"; else echo "  FAIL  $desc expected $expect: $out"; fail=1; fi
}
echo 'vacuous-assert-guard:'
run block Write a_test.rb content 'assert true' 'Write catches assert true'
run block Edit a_test.rb new_string 'assert(true)' 'Edit catches parenthesized assert true'
run block MultiEdit a_test.rb edits $'flag = true\nassert flag' 'MultiEdit catches constant true variable'
run block Write a_test.rb content $'flag = true\nassert flag' 'Write catches constant true variable'
run pass Edit a_test.rb new_string $'res = false\nif cond then res = true end\nassert res' 'reassignment allows assertion'
run pass Write a_test.rb content $'res = false\nif (@obj != nil) then\n  res = true\nend\nassert res' 'false then true assignment is allowed'
run pass Edit a_test.rb new_string $'res = true\nif bad then res = false end\nassert res' 'inline false assignment allows assertion'
run pass Write a_test.rb content 'assert true == x' 'true comparison is allowed'
run pass Edit a_test.rb new_string $'flag = true\nassert flag.valid?' 'predicate assertion is allowed'
run pass Write a_test.rb content $'flag = true\nassert flag == other' 'comparison assertion is allowed'
run block Write a_test.rb content "assert true, 'msg'" 'assert true with message blocks'
run block Edit a_test.rb new_string $'res = true\n@obj.reversiPlayEnd()\nassert res' 'intervening method call does not invalidate assignment'
run block MultiEdit a_test.rb edits 'assert(true)' 'parenthesized true blocks'
run block Write a_test.rb content $'test_one do\n res = true\n assert res.valid?\nend\ntest_two do\n assert res\nend' 'second test block is independently checked'
run pass Write a_test.rb content 'assert true_flag' 'true-prefixed variable allowed'
run pass Edit a_test.rb new_string 'assert_equal true, x' 'assert_equal true allowed'
run pass Write a_test.rb content '# assert true' 'comment is ignored'
run pass Edit sample_test.txt new_string 'assert true' 'other extension allowed'
# Invalid JSON and unsupported tools are explicit pass-throughs.
out=$(printf '{bad' | bash "$HOOK"); [ "$out" = '{}' ] || { echo 'FAIL invalid JSON'; fail=1; }
out=$(jq -nc '{tool_name:"Bash",tool_input:{file_path:"a_test.rb",content:"assert true"}}' | bash "$HOOK"); [ "$out" = '{}' ] || { echo 'FAIL other tool'; fail=1; }
[ "$fail" -eq 0 ] || exit 1
echo 'vacuous-assert-guard: all cases passed'
