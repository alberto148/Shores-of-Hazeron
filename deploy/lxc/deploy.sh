#!/usr/bin/env bash
# Builds this checkout on hazeron-dev, installs it on both server containers, restarts them and logs in.
# The first run also sets the server containers up. Players are disconnected while it runs.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$here/../.." && pwd)
set -a; . /etc/hazeron/farm.env; set +a

cmake -S "$repo" -B "$repo/build" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "$repo/build" --target servers AuLoginTest

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage"/{lib,sql,setup}
cp -r "$repo/build/bin" "$stage/bin"
cp -a "$repo"/build/lib/*.so* "$stage/lib/"
install -m 755 "$repo/docker/health-port.sh" "$stage/bin/health-port"
cp "$repo"/shell.scripts/*.sql "$stage/sql/"
cp -r "$repo/motds" "$stage/motds"
cp "$here"/{setup-server.sh,wait-for,hazeron@.service} "$repo/docker/postgres/init.sh" \
    "$repo/docker/shutdown.conf" "$repo/deploy/packages-runtime.txt" /etc/hazeron/farm.env "$stage/setup/"
chmod 700 "$stage/setup"

on() { ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new "root@$1" "${@:2}"; }

# Two worktrees can build at once, but only one can deploy.
exec 9>/run/hazeron-deploy.lock
flock -n 9 || { echo "Waiting for another deploy to finish"; flock 9; }

# Scene workers save to the database as they stop, so they go before everything they depend on.
for unit in scene-worker scene-manager; do on "$WORKER_IP" "systemctl stop hazeron@$unit 2>/dev/null || true"; done
on "$MASTER_IP" "systemctl stop 'hazeron@*'"
on "$WORKER_IP" "systemctl stop 'hazeron@*'"

for ip in "$WORKER_IP" "$MASTER_IP"; do
    on "$ip" 'command -v rsync >/dev/null || { apt-get update -q && DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -yq rsync; }'
    rsync -a --delete "$stage/" "root@$ip:/opt/hazeron/"
done
on "$WORKER_IP" /opt/hazeron/setup/setup-server.sh worker
on "$MASTER_IP" /opt/hazeron/setup/setup-server.sh master
on "$MASTER_IP" /opt/hazeron/setup/setup-server.sh wait 16757 16758 16756 16759
on "$WORKER_IP" /opt/hazeron/setup/setup-server.sh wait 16757 16758 16756 16769 16800 16801

QT_QPA_PLATFORM=offscreen "$repo/build/bin/AuLoginTest" "$MASTER_IP" "$LOCAL_PLAYER_NAME" "$LOCAL_PLAYER_PASSWORD"
