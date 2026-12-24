#!/usr/bin/env bash
# Builds this checkout, runs it on hazeron-dev's own private servers and database, and logs in.
# The live servers are not involved. Anything after the script name goes to docker compose instead,
# for example: dev-servers.sh logs -f scene-worker, or dev-servers.sh down --volumes for a new universe.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$here/../.." && pwd)
compose() {
    docker compose --project-directory "$repo" -f "$repo/compose.yaml" -f "$here/compose.dev.yaml" \
        --env-file /etc/hazeron/dev.env "$@"
}

if (($#)); then compose "$@"; exit; fi
"$here/build.sh"
compose up --build --wait
compose run --rm login-test
