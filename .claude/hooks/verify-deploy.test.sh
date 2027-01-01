#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
check() {
  local label=$1 expected=$2; shift 2
  local rc=0
  "$@" >"$TMP/out" 2>&1 || rc=$?
  if [[ $rc == "$expected" ]]; then echo "ok - $label"; PASS=$((PASS + 1)); else echo "FAIL - $label expected $expected got $rc"; cat "$TMP/out"; FAIL=$((FAIL + 1)); fi
}
site="$TMP/site"
git init -q "$site"
git -C "$site" config user.name test
git -C "$site" config user.email test@example.invalid
mkdir -p "$site/app" "$site/public" "$site/bin" "$site/config"
for file in Dockerfile .dockerignore Gemfile Gemfile.lock entrypoint.sh config.ru Rakefile app/app.rb bin/rails config/routes.rb public/index.html; do
  mkdir -p "$site/$(dirname "$file")"
  printf 'initial\n' > "$site/$file"
done
git -C "$site" add .
git -C "$site" commit -qm initial
old=$(git -C "$site" rev-parse HEAD)
printf 'docs\n' > "$site/notes.md"
git -C "$site" add notes.md
git -C "$site" commit -qm docs
same=$(git -C "$site" rev-parse HEAD)
printf 'changed\n' > "$site/Dockerfile"
git -C "$site" add Dockerfile
git -C "$site" commit -qm site-change
changed=$(git -C "$site" rev-parse HEAD)
mkdir "$TMP/bin"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$RUNS"\n' > "$TMP/bin/curl"
chmod +x "$TMP/bin/curl"
run_verify() {
  env -C "$site" PATH="$TMP/bin:$PATH" RUNS="$1" bash "$ROOT/scripts/verify-deploy.sh" https://site.invalid "$2" 0
}
check 'accepts the exact deployed commit' 0 run_verify "$changed" "$changed"
check 'accepts older commit with the same site files' 0 run_verify "$old" "$same"
check 'rejects different deployed site files' 1 run_verify "$old" "$changed"
[[ $FAIL == 0 ]]
echo "$PASS passed, $FAIL failed"
