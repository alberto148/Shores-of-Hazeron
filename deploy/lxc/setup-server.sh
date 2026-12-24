#!/usr/bin/env bash
# Sets up a server container and starts its servers. deploy.sh runs it after copying files to /opt/hazeron.
# usage: setup-server.sh master | worker | wait PORT...
set -euo pipefail
role=${1:-}
here=/opt/hazeron/setup

if [[ $role == wait ]]; then
    for _ in {1..300}; do
        /opt/hazeron/bin/health-port "${@:2}" && exit 0
        sleep 1
    done
    echo "error: ports ${*:2} are not all open after 5 minutes" >&2
    systemctl --no-pager status 'hazeron@*' >&2 || true
    exit 1
fi
[[ $role == master || $role == worker ]] || { echo "usage: setup-server.sh master|worker" >&2; exit 2; }
set -a; . "$here/farm.env"; set +a
export DEBIAN_FRONTEND=noninteractive
chmod 755 /opt/hazeron "$here"
chmod 600 "$here/farm.env"

if [[ ! -f /etc/hazeron/ready ]]; then
    apt-get update -q
    # Skips the disk wait after every file, which takes many minutes on network storage.
    apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends eatmydata
    xargs -a "$here/packages-runtime.txt" eatmydata apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends
    id hazeron >/dev/null 2>&1 || useradd --system --home-dir /var/lib/hazeron hazeron
    install -d /etc/hazeron
fi

# The servers find each other by these names.
sed -i '/# hazeron$/d' /etc/hosts
echo "$MASTER_IP login.hazeron.net mail.hazeron.net scene.hazeron.net # hazeron" >> /etc/hosts

(umask 077; cat > /etc/hazeron/farm.env <<EOF
AU_LOGIN_SERVER=$WORKER_IP
AU_MAIL_SERVER=$WORKER_IP
AU_LOGIN_DB_HOST=$WORKER_IP
AU_MAIL_DB_HOST=$WORKER_IP
AU_UNIVERSE_DB_HOST=$WORKER_IP
AU_DB_PASSWORD=$AU_DB_PASSWORD
AU_PUBLIC_ENDPOINTS=1
EOF
)

setup_database() {
    dpkg -s postgresql-14 >/dev/null 2>&1 || eatmydata apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends postgresql-14
    sync
    local conf=/etc/postgresql/14/main
    echo "listen_addresses = '*'" > "$conf/conf.d/hazeron.conf"
    if ! grep -q '# hazeron$' "$conf/pg_hba.conf"; then
        sed -i "1i local all aumaster scram-sha-256 # hazeron\nhost all audog $MASTER_IP/32 scram-sha-256 # hazeron\nhost all audog $WORKER_IP/32 scram-sha-256 # hazeron" "$conf/pg_hba.conf"
    fi
    systemctl restart postgresql

    local state
    state=$(cd / && runuser -u postgres -- psql -Atc \
        "SELECT coalesce(shobj_description(oid, 'pg_database'), 'incomplete') FROM pg_database WHERE datname = 'auUniverse'")
    case "$state" in
        'setup complete') return ;;
        '') ;;
        *) echo "error: an earlier database setup failed halfway. Drop auLogin, auMail, auUniverse, aumaster and audog, then retry." >&2; exit 1 ;;
    esac
    local passfile
    passfile=$(mktemp)
    echo "*:*:*:aumaster:$AU_DB_OWNER_PASSWORD" > "$passfile"
    chown postgres "$passfile"
    install -m 755 "$here/init.sh" /tmp/hazeron-init.sh
    chmod -R a+rX /opt/hazeron/sql
    (cd / && runuser -u postgres -- env POSTGRES_USER=postgres PGPASSFILE="$passfile" CREATE_LOCAL_PLAYER=true /tmp/hazeron-init.sh)
    rm -f "$passfile" /tmp/hazeron-init.sh
}

server() { # unit name, what it waits for, command
    install -d -o hazeron -g hazeron "/var/lib/hazeron/$1"
    (umask 077; printf 'WAIT_FOR=%s\nCOMMAND=/opt/hazeron/bin/%s\n' "$2" "$3" > "/etc/hazeron/$1.env")
    units+=("hazeron@$1")
}
units=()
if [[ $role == master ]]; then
    server login-master "" "AuLoginServer -master"
    server mail-master "" "AuMailServer -master"
    server scene-master "$WORKER_IP:16757 $WORKER_IP:16758 $WORKER_IP:5432" \
        "AuSceneServer -master -m16762 -lu1s0 -w$SERVER_LOGIN_PASSWORD"
    cp -r /opt/hazeron/motds "$here/shutdown.conf" /var/lib/hazeron/scene-master/
    chown -R hazeron:hazeron /var/lib/hazeron/scene-master
else
    setup_database
    server login-worker "$MASTER_IP:16757 $WORKER_IP:5432" "AuLoginServer -n$WORKER_IP"
    server mail-worker "$MASTER_IP:16758 $WORKER_IP:5432" "AuMailServer -n$WORKER_IP"
    server scene-manager "$MASTER_IP:16756 $MASTER_IP:16759" \
        "AuSceneServer -manager -n$WORKER_IP -p16769 -m16762 -s$MASTER_IP -lu1s1 -w$SERVER_LOGIN_PASSWORD"
    server scene-worker "$WORKER_IP:16756 $WORKER_IP:16769" \
        "AuSceneServer -n$WORKER_IP -p16800 -c16801 -m16763 -s$WORKER_IP -lu2s0 -w$SERVER_LOGIN_PASSWORD"
fi

install -m 644 "$here/hazeron@.service" /etc/systemd/system/hazeron@.service
systemctl daemon-reload
systemctl enable -q "${units[@]}"
systemctl restart --no-block "${units[@]}"
touch /etc/hazeron/ready
