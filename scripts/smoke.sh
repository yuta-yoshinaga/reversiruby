#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
image=$("$root/scripts/dev.sh" --image)
"$root/scripts/migrate.sh"
jar=$(mktemp)
id=
cleanup() {
  status=$?
  trap - EXIT
  if [[ -n $id && $status -ne 0 ]]; then docker logs "$id" >&2 || true; fi
  if [[ -n $id ]]; then docker rm -f "$id" >/dev/null 2>&1 || true; fi
  rm -f "$jar"
  exit "$status"
}
trap cleanup EXIT
id=$(docker run -d -p 127.0.0.1::3000 -u "$(id -u):$(id -g)" -e HOME=/tmp -e DISABLE_SPRING=1 -e RAILS_ENV=test -v "$root:/myapp" -w /myapp "$image" bundle exec rails server -b 0.0.0.0 -p 3000 -P /tmp/server.pid)
base="http://$(docker port "$id" 3000/tcp | head -n1)"
expect() {
  local body want
  local -a wants=("$1")
  shift
  while [[ ${1:-} != -- ]]; do wants+=("$1"); shift; done
  shift
  body=$(curl -fsS --max-time 10 "$@") || return 1
  for want in "${wants[@]}"; do
    [[ $body == *"$want"* ]] || { echo "no '$want' in reply to: $*" >&2; return 1; }
  done
}
needle=$(grep -oi 'reversi' "$root/public/index.html" | head -n1)
expect "$needle" -- --retry 60 --retry-delay 1 --retry-all-errors "$base/"
expect 'FrontController' -- "$base/js/func.js"
expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=setSetting' --data-urlencode 'para={"mMode":1,"mType":0,"mPlayer":1,"mAssist":0,"mGameSpd":0,"mEndAnim":0,"mMasuCntMenu":0,"mMasuCnt":8,"mPlayCpuInterVal":0,"mPlayDrawInterVal":0,"mEndDrawInterVal":0,"mEndInterVal":0,"mPlayerColor1":"#000000","mPlayerColor2":"#ffffff","mBackGroundColor":"#00aa00","mBorderColor":"#000000"}' "$base/FrontController"
expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=reset' "$base/FrontController"
# An illegal move also replies [SUCCESS]; only a legal one draws a square.
expect '[SUCCESS]' 'DrawSingle' -- -c "$jar" -b "$jar" -d 'func=reversiPlay' -d 'y=2' -d 'x=4' "$base/FrontController"
echo "$image smoke checks passed"
