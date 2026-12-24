#!/usr/bin/env bash
# Prepares hazeron-dev: build tools, an SSH key for deploying, and the farm's settings.
# usage: setup-dev.sh MASTER_IP WORKER_IP
set -euo pipefail
(($# == 2)) || { echo "usage: setup-dev.sh MASTER_IP WORKER_IP" >&2; exit 2; }
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

"$here/../setup-build.sh"
xargs -a "$here/../packages-runtime.txt" apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends
apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends curl gdb gh less postgresql-client ripgrep rsync tmux vim

install -d -m 700 /root/.ssh
[[ -f /root/.ssh/id_ed25519 ]] || ssh-keygen -q -t ed25519 -N '' -C hazeron-dev -f /root/.ssh/id_ed25519

secret() { od -An -N16 -tx1 /dev/urandom | tr -d ' \n'; }
if [[ ! -f /etc/hazeron/farm.env ]]; then
    install -d -m 700 /etc/hazeron
    (umask 077; cat > /etc/hazeron/farm.env <<EOF
MASTER_IP=$1
WORKER_IP=$2
AU_DB_PASSWORD=$(secret)
AU_DB_OWNER_PASSWORD=$(secret)
SERVER_LOGIN_PASSWORD=$(secret)
LOCAL_PLAYER_NAME=local
LOCAL_PLAYER_PASSWORD=$(secret)
EOF
    )
fi

# Claude Code. It stays off until someone signs in, see README.md.
[[ -x /root/.local/bin/claude ]] || curl -fsSL https://claude.ai/install.sh | bash
install -m 644 "$here/claude-remote-control.service" /etc/systemd/system/
systemctl daemon-reload
