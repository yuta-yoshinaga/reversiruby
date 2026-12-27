#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
image=$("$root/scripts/dev.sh" --image)
# Agents run this without a terminal, where docker rejects -t.
tty=()
if [[ -t 0 && -t 1 ]]; then tty=(-it); fi
exec docker run --rm --init "${tty[@]}" -u "$(id -u):$(id -g)" -e HOME=/tmp -e DISABLE_SPRING=1 -e RAILS_ENV=development -p 127.0.0.1:3000:3000 -v "$root:/myapp" -w /myapp "$image" bash -lc 'bundle exec rails db:migrate && bundle exec rails server -b 0.0.0.0 -p 3000'
