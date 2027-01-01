#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/other"
cat >"$tmp/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  image) exit 0 ;;
  run) printf '%s\n' "$*" >>"$DOCKER_RUNS"; count=0; [[ ! -f $DOCKER_RUNS.count ]] || read -r count <"$DOCKER_RUNS.count"; count=$((count + 1)); printf '%s\n' "$count" >"$DOCKER_RUNS.count"; printf 'container-id-%s\n' "$count" ;;
  port) printf '127.0.0.1:43210\n' ;;
  logs) printf '%s\n' "$*" >>"$DOCKER_CALLS" ;;
  rm) printf '%s\n' "$*" >>"$DOCKER_CALLS" ;;
  *) echo "unexpected docker command: $*" >&2; exit 2 ;;
esac
DOCKER
cat >"$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -euo pipefail
args="$*"
body=''
status=''
if [[ "$args" == *"/version"* ]]; then
  body=${CURL_VERSION:-0123456789abcdef0123456789abcdef01234567}
elif [[ "$args" == *"/no-such-page"* ]]; then
  if [[ ${CURL_PRODUCTION_ERRORS:-success} == development ]]; then
    body='Routing Error Rails.root'
    status=500
  else
    body="The page you were looking for doesn't exist."
    status=404
  fi
elif [[ "$args" == *"/FrontController"* && "$args" == *"broken"* ]]; then
  if [[ ${CURL_PRODUCTION_ERRORS:-success} == development ]]; then
    body='JSON::ParserError Rails.root'
  else
    body='{"auth":"","callbacks":{}}'
  fi
  status=${CURL_BAD_JSON_STATUS:-400}
elif [[ "$args" == *"/up"* ]]; then
  body='OK'
  status=200
elif [[ "$args" == -fsSI* ]]; then
  body='HTTP/1.1 200 OK'
  if [[ ${CURL_CACHE_HEADER:-present} == present ]]; then body+=$'\r\ncache-control: no-cache\r'; fi
  if [[ ${CURL_X_CONTENT_TYPE_OPTIONS_HEADER:-present} == present ]]; then body+=$'\r\nx-content-type-options: nosniff\r'; fi
  if [[ ${CURL_REFERRER_POLICY_HEADER:-present} == present ]]; then body+=$'\r\nreferrer-policy: same-origin\r'; fi
elif [[ "$args" == *"/js/func.js"* ]]; then
  body='FrontController'
elif [[ "$args" == *"Origin: https://other.example"* ]]; then
  status=${CURL_OTHER_SITE_STATUS:-403}
elif [[ "$args" == *"/FrontController"* ]]; then
  if [[ "$args" == *"func=reversiPlay"* ]]; then
    if [[ ${CURL_PLAY_RESPONSE:-success} == success ]]; then
      cookie=${args#* -c }
      cookie=${cookie%% *}
      if [[ "$args" == *"x=4"* ]]; then
        printf '%s\n' "$cookie" >>"$CURL_COOKIE_STATE"
        body='[SUCCESS] DrawSingle'
      elif [[ "$args" == *"x=5"* ]] && grep -Fxq "$cookie" "$CURL_COOKIE_STATE"; then
        body='[SUCCESS] DrawSingle'
      else
        body='illegal move'
      fi
    else
      body='no move'
    fi
  elif [[ "$args" == *"func=undo"* ]]; then
    body='[SUCCESS] {"func":"Moves","param1":"1e3","param2":"1"}'
  elif [[ "$args" == *"func=resume"* && ${CURL_RESUME:-success} == success ]]; then
    body='[SUCCESS] {"func":"DrawSingle","param1":2,"param2":5,"param3":2,"param4":0}'
  elif [[ "$args" == *"func=resume"* ]]; then
    body='[SUCCESS] {"func":"DrawSingle","param1":2,"param2":5,"param3":0,"param4":0}'
  else
    body='[SUCCESS]'
  fi
elif [[ "$args" == *"127.0.0.1:43210/"* ]]; then
  body='Reversi'
else
  echo "unexpected curl command: $args" >&2; exit 2
fi
if [[ "$args" == *" -o "* ]]; then
  out=${args#* -o }
  out=${out%% *}
  printf '%s' "$body" >"$out"
  printf '%s' "$status"
else
  if [[ -n ${CURL_FAIL_AT:-} ]]; then
    count=0
    [[ -f $CURL_CALL_COUNT ]] && read -r count <"$CURL_CALL_COUNT"
    count=$((count + 1))
    printf '%s\n' "$count" >"$CURL_CALL_COUNT"
    if [[ $count == "$CURL_FAIL_AT" ]]; then
      printf 'unexpected body\n'
      exit 0
    fi
  fi
  printf '%s\n' "$body"
fi
CURL
chmod +x "$tmp/bin/docker" "$tmp/bin/curl"

cat >"$tmp/bin/rails" <<'RAILS'
#!/usr/bin/env bash
printf 'rails env=%s secret=%s args=%s\n' "${RAILS_ENV:-}" "${SECRET_KEY_BASE:-}" "$*" >>"$ENTRYPOINT_CALLS"
RAILS
cat >"$tmp/bin/ruby" <<'RUBY'
#!/usr/bin/env bash
if [[ ${RUBY_FAIL:-} == yes ]]; then exit 7; fi
printf '%s\n' 'generated-secret-value'
RUBY
chmod +x "$tmp/bin/rails" "$tmp/bin/ruby"

export PATH="$tmp/bin:$PATH" DOCKER_CALLS="$tmp/docker.calls" DOCKER_RUNS="$tmp/docker.runs"
export CURL_COOKIE_STATE="$tmp/curl-cookie"
export CURL_CALL_COUNT="$tmp/curl-count"
: >"$CURL_COOKIE_STATE"

# Prove the image smoke check rejects detailed development error pages.
set +e
CURL_PRODUCTION_ERRORS=development "$root/scripts/smoke-image.sh" deploy-test >"$tmp/production-failure.out" 2>&1
production_failure_status=$?
set -e
if [[ $production_failure_status -eq 0 ]] || ! grep -q 'unexpected 404 response' "$tmp/production-failure.out"; then
  echo "smoke-image.sh did not reject development error pages" >&2
  exit 1
fi
CURL_PRODUCTION_ERRORS=success "$root/scripts/smoke-image.sh" deploy-test >/dev/null
set +e
CURL_CACHE_HEADER=missing "$root/scripts/smoke-image.sh" deploy-test >"$tmp/cache-failure.out" 2>&1
cache_failure_status=$?
set -e
if [[ $cache_failure_status -eq 0 ]] || ! grep -q 'missing cache-control' "$tmp/cache-failure.out"; then
  echo "smoke-image.sh accepted page files without cache-control" >&2
  exit 1
fi
set +e
CURL_X_CONTENT_TYPE_OPTIONS_HEADER=missing "$root/scripts/smoke-image.sh" deploy-test >"$tmp/x-content-type-options-failure.out" 2>&1
x_content_type_options_failure_status=$?
CURL_REFERRER_POLICY_HEADER=missing "$root/scripts/smoke-image.sh" deploy-test >"$tmp/referrer-policy-failure.out" 2>&1
referrer_policy_failure_status=$?
set -e
if [[ $x_content_type_options_failure_status -eq 0 ]] || ! grep -q 'missing x-content-type-options on page files' "$tmp/x-content-type-options-failure.out"; then
  echo "smoke-image.sh accepted page files without x-content-type-options" >&2
  exit 1
fi
if [[ $referrer_policy_failure_status -eq 0 ]] || ! grep -q 'missing referrer-policy on page files' "$tmp/referrer-policy-failure.out"; then
  echo "smoke-image.sh accepted page files without referrer-policy" >&2
  exit 1
fi

# Call 6 names its own site, and calls 7 and 8 are the two moves.
for fail_at in 1 6 7 8; do
  echo 0 >"$CURL_CALL_COUNT"
  set +e
  CURL_FAIL_AT=$fail_at bash -c 'set +e; source "$1/scripts/lib/smoke_checks.sh"; smoke_checks http://127.0.0.1:43210 "$2" Reversi test' _ "$root" "$tmp/jar" >"$tmp/check-failure-$fail_at.out" 2>&1
  checks_failure_status=$?
  set -e
  if [[ $checks_failure_status -eq 0 || $(<"$CURL_CALL_COUNT") != "$fail_at" ]] ||
    grep -q 'smoke checks passed' "$tmp/check-failure-$fail_at.out"; then
    echo "smoke_checks accepted curl failure at step $fail_at" >&2
    exit 1
  fi
done
set +e
CURL_PLAY_RESPONSE=failure "$root/scripts/smoke.sh" >"$tmp/failure.out" 2>&1
failure_status=$?
set -e
if [[ $failure_status -eq 0 ]]; then
  echo "smoke.sh accepted a failed reversiPlay response" >&2
  exit 1
fi
if ! grep -q '^rm -f container-id-[0-9]*$' "$DOCKER_CALLS"; then
  echo "smoke.sh did not remove its container after failure" >&2
  exit 1
fi

CURL_PLAY_RESPONSE=success "$root/scripts/smoke.sh" >/dev/null
set +e
CURL_RESUME=new-game "$root/scripts/smoke.sh" >"$tmp/resume.out" 2>&1
resume_status=$?
CURL_BAD_JSON_STATUS=500 "$root/scripts/smoke-image.sh" deploy-test >"$tmp/bad-json-status.out" 2>&1
bad_json_status=$?
CURL_OTHER_SITE_STATUS=200 "$root/scripts/smoke.sh" >"$tmp/other-site.out" 2>&1
other_site_status=$?
set -e
if [[ $resume_status -eq 0 ]] || ! grep -q 'param3' "$tmp/resume.out"; then
  echo "smoke checks accepted a resume that started a new game" >&2
  exit 1
fi
if [[ $other_site_status -eq 0 ]] || ! grep -q 'cross-site' "$tmp/other-site.out"; then
  echo "smoke checks accepted a command from another site" >&2
  exit 1
fi
if [[ $bad_json_status -eq 0 ]] || ! grep -q 'unexpected 400 response (HTTP 500)' "$tmp/bad-json-status.out"; then
  echo "smoke checks accepted a malformed setting response other than HTTP 400" >&2
  exit 1
fi

: >"$DOCKER_CALLS"
: >"$DOCKER_RUNS"
CURL_PLAY_RESPONSE=success "$root/scripts/smoke-image.sh" deploy-test >/dev/null
grep -q -- '-p 127.0.0.1::10000 -e PORT=10000 deploy-test' "$DOCKER_RUNS" || {
  echo "smoke-image.sh did not start the image with the deploy port" >&2
  exit 1
}
if grep -q -- '-v ' "$DOCKER_RUNS" || grep -q -- ' -u ' "$DOCKER_RUNS"; then
  echo "smoke-image.sh mounted the repository or changed the container user" >&2
  exit 1
fi
grep -q '^rm -f container-id-[0-9]*$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not remove its container after success" >&2
  exit 1
}

export ENTRYPOINT_CALLS="$tmp/entrypoint.calls"
: >"$ENTRYPOINT_CALLS"
env -u SECRET_KEY_BASE RAILS_ENV=production bash "$root/entrypoint.sh" rails web >"$tmp/entrypoint.out" 2>"$tmp/entrypoint.err"
grep -q '^rails env=production secret=generated-secret-value args=web$' "$ENTRYPOINT_CALLS" || {
  echo "entrypoint.sh did not pass a generated secret to rails" >&2
  exit 1
}
if grep -q 'generated-secret-value' "$tmp/entrypoint.out" "$tmp/entrypoint.err"; then
  echo "entrypoint.sh logged the generated secret" >&2
  exit 1
fi

: >"$ENTRYPOINT_CALLS"
SECRET_KEY_BASE=provided-secret RAILS_ENV=development bash "$root/entrypoint.sh" rails web >"$tmp/entrypoint.out" 2>"$tmp/entrypoint.err"
grep -q '^rails env=development secret=provided-secret args=web$' "$ENTRYPOINT_CALLS" || {
  echo "entrypoint.sh did not preserve the configured secret" >&2
  exit 1
}
if grep -q 'provided-secret' "$tmp/entrypoint.out" "$tmp/entrypoint.err"; then
  echo "entrypoint.sh logged the configured secret" >&2
  exit 1
fi

: >"$ENTRYPOINT_CALLS"
set +e
RUBY_FAIL=yes env -u SECRET_KEY_BASE RAILS_ENV=production bash "$root/entrypoint.sh" rails web >"$tmp/entrypoint.out" 2>"$tmp/entrypoint.err"
ruby_failure_status=$?
set -e
if [[ $ruby_failure_status -eq 0 ]] || [[ -s $ENTRYPOINT_CALLS ]]; then
  echo "entrypoint.sh continued after secret generation failed" >&2
  exit 1
fi

: >"$DOCKER_CALLS"
set +e
CURL_PLAY_RESPONSE=failure "$root/scripts/smoke-image.sh" deploy-test >"$tmp/image-failure.out" 2>&1
image_failure_status=$?
set -e
if [[ $image_failure_status -eq 0 ]]; then
  echo "smoke-image.sh accepted a failed reversiPlay response" >&2
  exit 1
fi
grep -q '^logs container-id-[0-9]*$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not print container logs after failure" >&2
  exit 1
}
grep -q '^rm -f container-id-[0-9]*$' "$DOCKER_CALLS" || {
  echo "smoke-image.sh did not remove its container after failure" >&2
  exit 1
}

if CURL_VERSION=unknown "$root/scripts/smoke-image.sh" deploy-test >"$tmp/version-failure.out" 2>&1; then
  echo "smoke-image.sh accepted a server that does not know its version" >&2
  exit 1
fi
grep -q '/version returns RENDER_GIT_COMMIT' "$tmp/version-failure.out"

image_from_root=$(cd "$root" && "$root/scripts/dev.sh" --image)
image_from_other=$(cd "$tmp/other" && "$root/scripts/dev.sh" --image)
if [[ $image_from_root != "$image_from_other" ]]; then
  echo "dev.sh image differs by caller directory: $image_from_root vs $image_from_other" >&2
  exit 1
fi
echo "smoke/dev checks passed"
