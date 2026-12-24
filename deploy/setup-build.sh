#!/usr/bin/env bash
# Installs what the server build needs on Ubuntu 22.04 or 24.04. Used by hazeron-dev and by cloud agents.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
# eatmydata skips the disk wait after every file, which takes many minutes on network storage.
apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends eatmydata
xargs -a packages-build.txt eatmydata apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends
