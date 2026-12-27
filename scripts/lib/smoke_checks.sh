#!/usr/bin/env bash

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
  smoke_expect "$needle" -- --retry 60 --retry-delay 1 --retry-all-errors "$base/"
  smoke_expect 'FrontController' -- "$base/js/func.js"
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=setSetting' --data-urlencode 'para={"mMode":1,"mType":0,"mPlayer":1,"mAssist":0,"mGameSpd":0,"mEndAnim":0,"mMasuCntMenu":0,"mMasuCnt":8,"mPlayCpuInterVal":0,"mPlayDrawInterVal":0,"mEndDrawInterVal":0,"mEndInterVal":0,"mPlayerColor1":"#000000","mPlayerColor2":"#ffffff","mBackGroundColor":"#00aa00","mBorderColor":"#000000"}' "$base/FrontController"
  smoke_expect '[SUCCESS]' -- -c "$jar" -b "$jar" -d 'func=reset' "$base/FrontController"
  # A legal move must draw a square; an illegal one also replies [SUCCESS].
  smoke_expect '[SUCCESS]' 'DrawSingle' -- -c "$jar" -b "$jar" -d 'func=reversiPlay' -d 'y=2' -d 'x=4' "$base/FrontController"
  echo "$label smoke checks passed"
}
