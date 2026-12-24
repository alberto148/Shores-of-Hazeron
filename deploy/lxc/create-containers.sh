#!/usr/bin/env bash
# Creates the Hazeron containers on a Proxmox VE node, builds the servers and starts them.
# Run it as root on the node. It only creates new containers. See deploy/lxc/README.md.
set -euo pipefail

usage() {
    cat <<'USAGE'
usage: create-containers.sh --ips MASTER,WORKER,DEV --gateway IP --storage NAME [options]

  --ips M,W,D       three free addresses, for hazeron-master, hazeron-worker and hazeron-dev
  --gateway IP      the network's router
  --storage NAME    Proxmox storage for the container disks (pvesm status lists them)
  --template-storage NAME   storage for the Ubuntu template (default: local)
  --prefix N        network prefix length (default: 24)
  --bridge NAME     bridge to attach to (default: vmbr0)
  --nameserver IP   DNS server (default: the node's own setting)
  --ssh-key FILE    public keys allowed to log in to hazeron-dev
  --repo URL        repository to clone (default: https://github.com/alberto148/Shores-of-Hazeron)
  --branch NAME     branch to build (default: main)
  --dry-run         check everything and show the plan, but create nothing
USAGE
}
die() { echo "error: $*" >&2; exit 1; }

ips='' gateway='' storage='' nameserver='' ssh_key='' dry_run=''
template_storage=local prefix=24 bridge=vmbr0
repo=https://github.com/alberto148/Shores-of-Hazeron branch=main
while (($#)); do
    case "$1" in
        --dry-run) dry_run=1; shift; continue ;;
        -h|--help) usage; exit 0 ;;
    esac
    (($# > 1)) || die "$1 needs a value"
    case "$1" in
        --ips) ips=$2 ;;
        --gateway) gateway=$2 ;;
        --storage) storage=$2 ;;
        --template-storage) template_storage=$2 ;;
        --prefix) prefix=$2 ;;
        --bridge) bridge=$2 ;;
        --nameserver) nameserver=$2 ;;
        --ssh-key) ssh_key=$2 ;;
        --repo) repo=$2 ;;
        --branch) branch=$2 ;;
        *) usage >&2; die "unknown option $1" ;;
    esac
    shift 2
done
[[ $ips && $gateway && $storage ]] || { usage >&2; exit 2; }
IFS=, read -r master_ip worker_ip dev_ip extra <<<"$ips"
[[ $master_ip && $worker_ip && $dev_ip && -z ${extra:-} ]] || die "--ips needs three addresses"
[[ $master_ip != "$worker_ip" && $master_ip != "$dev_ip" && $worker_ip != "$dev_ip" ]] \
    || die "the three addresses must differ"
[[ -z $ssh_key || -r $ssh_key ]] || die "cannot read $ssh_key"
command -v pct >/dev/null || die "pct not found: run this on a Proxmox VE node"
command -v ping >/dev/null || die "ping not found"

# Checks before anything is created.
existing=$(pvesh get /cluster/resources --type vm --output-format json)
for name in hazeron-master hazeron-worker hazeron-dev; do
    ! grep -q "\"name\":\"$name\"" <<<"$existing" || die "a guest named $name already exists"
done
for ip in "$master_ip" "$worker_ip" "$dev_ip"; do
    ! ping -c1 -W1 "$ip" >/dev/null 2>&1 || die "$ip is already in use"
    # A host that ignores ping still answers ARP.
    ! ip neigh show "$ip" | grep -q lladdr || die "$ip is already in use"
done
pvesm status --storage "$storage" --content rootdir | grep -q "^$storage " \
    || die "storage $storage does not exist here or does not hold containers"

pvesm status --storage "$template_storage" --content vztmpl | grep -q "^$template_storage " \
    || die "storage $template_storage does not exist here or does not hold templates"
ip link show "$bridge" >/dev/null 2>&1 || die "there is no bridge $bridge on this node"

template=$(pveam list "$template_storage" | grep -o "[^ ]*ubuntu-22\.04-standard[^ ]*" | sort -V | tail -1 || true)
echo "Node $(hostname): bridge $bridge, disks on $storage, template ${template:-to be downloaded to $template_storage}"
echo "  hazeron-master  $master_ip  2 cores, 2 GB RAM,  8 GB disk"
echo "  hazeron-worker  $worker_ip  4 cores, 4 GB RAM, 32 GB disk (PostgreSQL)"
echo "  hazeron-dev     $dev_ip  8 cores, 8 GB RAM, 40 GB disk (builds $repo, $branch)"
[[ -z $dry_run ]] || exit 0

if [[ -z $template ]]; then
    # Proxmox VE 9 no longer lists this template for pveam, but still hosts it. The checksum is from Proxmox's
    # signed list for version 8.
    file=ubuntu-22.04-standard_22.04-1_amd64.tar.zst
    pvesh create "/nodes/$(hostname)/storage/$template_storage/download-url" --content vztmpl --filename "$file" \
        --url "https://download.proxmox.com/images/system/$file" --checksum-algorithm sha512 --checksum \
        cf617c11232c3fbce1ba9f7146ac194561411c292c445b2a5c9affe5f09729f5c38315619de4d649ff63e31dd5b536ea081fdde1b7792e6e521d1694ac7c9cb8
    template="$template_storage:vztmpl/$file"
fi

# The scene master can't save or exit once the database on hazeron-worker is gone. Proxmox stops guests in
# reverse order, so the worker comes first here and is stopped last.
create() { # name ip cores memory disk order; prints the new id
    local id
    id=$(pvesh get /cluster/nextid | tr -d '"')
    local features=nesting=1
    # Docker, for the private servers on hazeron-dev, needs keyctl.
    [[ $1 != hazeron-dev ]] || features+=,keyctl=1
    local options=(--hostname "$1" --unprivileged 1 --features "$features" --onboot 1
        --startup "order=$6,down=600"
        --cores "$3" --memory "$4" --swap 512 --rootfs "$storage:$5"
        --net0 "name=eth0,bridge=$bridge,ip=$2/$prefix,gw=$gateway"
        --tags hazeron --description "Shores of Hazeron, see deploy/lxc/README.md")
    [[ -z $nameserver ]] || options+=(--nameserver "$nameserver")
    [[ $1 != hazeron-dev || -z $ssh_key ]] || options+=(--ssh-public-keys "$ssh_key")
    pct create "$id" "$template" "${options[@]}" >&2
    pct start "$id" >&2
    echo "$id"
}
master=$(create hazeron-master "$master_ip" 2 2048 8 902)
worker=$(create hazeron-worker "$worker_ip" 4 4096 32 901)
dev=$(create hazeron-dev "$dev_ip" 8 8192 40 903)
echo "Created $master (hazeron-master), $worker (hazeron-worker) and $dev (hazeron-dev)"

for id in "$master" "$worker" "$dev"; do
    for attempt in {1..60}; do
        pct exec "$id" -- getent hosts archive.ubuntu.com >/dev/null 2>&1 && break
        ((attempt < 60)) || die "container $id has no working network or DNS"
        sleep 1
    done
done

pct exec "$dev" -- env DEBIAN_FRONTEND=noninteractive bash -c \
    'apt-get update -q && apt-get -o DPkg::Lock::Timeout=600 install -yq --no-install-recommends ca-certificates git openssh-client'
pct exec "$dev" -- git clone --branch "$branch" "$repo" /root/hazeron
pct exec "$dev" -- /root/hazeron/deploy/lxc/setup-dev.sh "$master_ip" "$worker_ip"

# hazeron-dev deploys to the two servers as root over SSH.
key=$(pct exec "$dev" -- cat /root/.ssh/id_ed25519.pub)
for id in "$master" "$worker"; do
    pct exec "$id" -- bash -c 'umask 077 && mkdir -p /root/.ssh && echo "$1" >> /root/.ssh/authorized_keys' _ "$key"
done
pct exec "$dev" -- /root/hazeron/deploy/lxc/deploy.sh

echo
echo "Running. Clients log in to $master_ip."
echo "The player account and all passwords are in /etc/hazeron/farm.env on hazeron-dev ($dev)."
