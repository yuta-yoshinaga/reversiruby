#!/bin/bash
set -e

# Remove a potentially pre-existing server.pid for Rails.
rm -f /myapp/tmp/pids/server.pid

if [[ -z ${SECRET_KEY_BASE:-} ]]; then
  # Rails requires a secret in production; no game state depends on it surviving a restart.
  secret_key_base=$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')
  export SECRET_KEY_BASE="$secret_key_base"
fi

# Then exec the container's main process (what's set as CMD in the Dockerfile).
exec "$@"
