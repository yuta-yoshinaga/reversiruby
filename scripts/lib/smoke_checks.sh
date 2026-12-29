#!/usr/bin/env bash

smoke_settings='{"mMode":1,"mType":0,"mPlayer":1,"mAssist":0,"mGameSpd":0,"mEndAnim":0,"mMasuCntMenu":0,"mMasuCnt":8,"mPlayCpuInterVal":0,"mPlayDrawInterVal":0,"mEndDrawInterVal":0,"mEndInterVal":0,"mPlayerColor1":"#000000","mPlayerColor2":"#ffffff","mBackGroundColor":"#00aa00","mBorderColor":"#000000"}'

smoke_expect() {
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

smoke_checks() {
  local base=$1 jar=$2 needle=$3 label=$4
  smoke_expect "$needle" -- --retry 60 --retry-delay 1 --retry-all-errors "$base/" || return 1
  smoke_expect 'FrontController' -- "$base/js/func.js" || return 1
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=setSetting' --data-urlencode "para=$smoke_settings" "$base/FrontController" || return 1
  smoke_expect '' -- "$base/up" || return 1
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=reset' "$base/FrontController" || return 1
  local status
  status=$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' -c "$jar" -b "$jar" -H 'Origin: https://other.example' -d 'func=reset' "$base/FrontController") || return 1
  if [[ $status != 403 ]]; then
    echo "unexpected cross-site reset status: HTTP $status" >&2
    return 1
  fi
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -H "Origin: $base" -d 'func=redraw' "$base/FrontController" || return 1
  # A legal move must draw a square; an illegal one also replies [SUCCESS].
  smoke_expect '[SUCCESS]' 'DrawSingle' -- -c "$jar" -b "$jar" -d 'func=reversiPlay' -d 'y=2' -d 'x=4' "$base/FrontController" || return 1
  # This move is legal only when the first move was saved in the game cookie.
  smoke_expect '[SUCCESS]' 'DrawSingle' -- -c "$jar" -b "$jar" -d 'func=reversiPlay' -d 'y=2' -d 'x=5' "$base/FrontController" || return 1
  # A new game would have no stone on the square of the second move.
  smoke_expect '[SUCCESS]' '"param1":2,"param2":5,"param3":2' -- -c "$jar" -b "$jar" -d 'func=resume' --data-urlencode "para=$smoke_settings" "$base/FrontController" || return 1
  smoke_expect '[SUCCESS]' '"func":"Moves","param1":"1e3","param2":"1"' -- -c "$jar" -b "$jar" -d 'func=undo' "$base/FrontController" || return 1
  # Restore the second move so the image restart check can prove it survived.
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=reversiPlay' -d 'y=2' -d 'x=5' "$base/FrontController" || return 1
  echo "$label smoke checks passed"
}

smoke_production_errors() {
  local base=$1 body status
  body=$(mktemp)

  status=$(curl -sS --max-time 10 -o "$body" -w '%{http_code}' "$base/no-such-page") || {
    rm -f "$body"
    return 1
  }
  if [[ $status != 404 ]] || ! grep -qF "The page you were looking for doesn't exist." "$body" ||
    grep -qE 'Routing Error|Rails.root' "$body"; then
    echo "unexpected 404 response (HTTP $status)" >&2
    rm -f "$body"
    return 1
  fi

  status=$(curl -sS --max-time 10 -o "$body" -w '%{http_code}' -d 'func=setSetting' --data-urlencode 'para={broken' "$base/FrontController") || {
    rm -f "$body"
    return 1
  }
  if [[ $status != 400 ]] || ! grep -qF '"auth":""' "$body" || ! grep -qF '"callbacks":{}' "$body" ||
    grep -qE 'JSON::ParserError|ReversiSetting::InvalidSetting' "$body"; then
    echo "unexpected 400 response (HTTP $status)" >&2
    rm -f "$body"
    return 1
  fi
  rm -f "$body"
}
