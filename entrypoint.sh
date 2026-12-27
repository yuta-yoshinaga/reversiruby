#!/bin/bash
set -e

# Remove a potentially pre-existing server.pid for Rails.
rm -f /myapp/tmp/pids/server.pid

if [[ -z ${SECRET_KEY_BASE:-} ]]; then
  # SQLite and sessions are inside the container, so a restart loses session data.
  secret_key_base=$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')
  export SECRET_KEY_BASE="$secret_key_base"
fi

rails db:migrate

# Then exec the container's main process (what's set as CMD in the Dockerfile).
exec "$@"
