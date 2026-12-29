#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/d"
python3 -I -B - "$SCRIPT_DIR/lib/shell_segments.py" "$TMP" <<'PY'
import importlib.util
import sys
spec = importlib.util.spec_from_file_location("shell_segments", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
root = sys.argv[2]
def cmds(source): return module.commands(source, root)
assert cmds('git restore ' + chr(92) + '\n README.md') == [('git', ['restore', 'README.md'], root)]
assert cmds('echo $((1<<2))\ngit restore x') == [('echo', ['$((1<<2))'], root), ('git', ['restore', 'x'], root)]
assert cmds('cat <<< "hi"\ngit restore x')[-1] == ('git', ['restore', 'x'], root)
assert cmds("cat <<'EOF'\ngit restore x\nEOF\ngit status") == [('cat', [], root), ('git', ['status'], root)], cmds("cat <<'EOF'\ngit restore x\nEOF\ngit status")
assert cmds('git restore x 2>&1 | tail -3') == [('git', ['restore', 'x'], root), ('tail', ['-3'], root)]
assert cmds("git commit -m $'don\\'t' # comment") == [('git', ['commit', '-m', "don't"], root)]
assert cmds('echo ${#x} a#b') == [('echo', ['${#x}', 'a#b'], root)]
assert cmds('git push>log') == [('git', ['push'], root)]
assert cmds("bash -c 'cd d && git push'")[-1] == ('git', ['push'], root + '/d')
assert cmds('(cd d); git push') == [('git', ['push'], root)]
assert cmds('x="$(git push)"')[-1] == ('git', ['push'], root)
try:
    cmds('git restore "x')
except ValueError:
    pass
else:
    raise AssertionError('unclosed quote did not raise ValueError')
PY
echo 'shell-segments: all cases passed'
