#!/usr/bin/env bash
# Installs what the server build needs on Ubuntu 22.04 or 24.04. Used by hazeron-dev and by cloud agents.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
xargs -a packages-build.txt apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends
