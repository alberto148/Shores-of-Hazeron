# Running the servers in LXC containers on Proxmox

One script creates three unprivileged Ubuntu 22.04 containers, builds the servers and starts them:

| Container | Runs |
| --- | --- |
| `hazeron-master` | Login, mail and scene masters. Clients log in here. |
| `hazeron-worker` | PostgreSQL, login and mail workers, scene manager and scene worker |
| `hazeron-dev` | A checkout in `/root/hazeron`, the build tools, private test servers, and SSH access to the other two |

The scene master and scene manager can't share an address, so the servers need two containers.

## Creating them

You need three free addresses. As root on the Proxmox node, get the script and check the plan first:

```bash
curl -fsSLO https://raw.githubusercontent.com/alberto148/Shores-of-Hazeron/main/deploy/lxc/create-containers.sh
bash create-containers.sh --ips MASTER,WORKER,DEV --gateway ROUTER --storage STORAGE --dry-run
```

Add `--bridge` if the node's network for containers isn't `vmbr0`, and `--nameserver` if the node uses a DNS server
that only it can reach, such as `127.0.0.53`.

Run it again without `--dry-run` to create them. It takes the next free container ids, and stops before creating
anything if an address is in use or a container with one of these names exists. `--help` lists the other options,
such as `--ssh-key` for logging in to `hazeron-dev` directly.

If it fails after creating the containers, fix the cause and finish from `hazeron-dev` with
`deploy/lxc/deploy.sh`, or destroy the three new containers and start again.

## Developing

On `hazeron-dev`, change the code in `/root/hazeron`, or in a git worktree per job, then try it:

```bash
deploy/lxc/dev-servers.sh
```

It builds that checkout (compiled files are shared between worktrees), runs it with its own database inside `hazeron-dev`, and checks that a login is accepted. Point
a game client at `hazeron-dev` to play on it. There is one set of these servers, so the last checkout to run it is the
one that is up. `dev-servers.sh down --volumes` deletes its universe, and `/etc/hazeron/dev.env` has its passwords.

### Claude Code on hazeron-dev

It is installed but needs you to sign in once. On `hazeron-dev`:

```bash
cd /root/hazeron
~/.local/bin/claude auth login
~/.local/bin/claude remote-control --spawn worktree   # answer y to its questions, then stop it with Ctrl+C
systemctl enable --now claude-remote-control
gh auth login && gh auth setup-git                    # lets it push branches and open pull requests
```

After that you can start sessions there from the Claude app. Each one gets its own git worktree.

## Updating the live servers

`hazeron-master` and `hazeron-worker` are live. Once a change is merged, update `/root/hazeron` to `main` and run:

```bash
deploy/lxc/deploy.sh
```

It builds that checkout, installs it on both live containers, restarts them and checks that a login is accepted.
Only changed files are recompiled. It disconnects players, and the universe is kept.

## Looking after it

| Command | Where | What it does |
| --- | --- | --- |
| `systemctl status 'hazeron@*'` | either server | Shows each server |
| `journalctl -fu hazeron@scene-worker` | `hazeron-worker` | Follows one server's log |
| `cat /etc/hazeron/farm.env` | `hazeron-dev` | Shows the addresses, player account and generated passwords |

The servers save the universe before they exit, and the database is on `hazeron-worker`. If you shut containers down
by hand, stop `hazeron-master` first, then `hazeron-worker`, and allow more than the default 60 seconds, for example
`pct shutdown ID --timeout 600`. When the whole node shuts down, Proxmox does this by itself.

The database is only reachable from the two server containers. The game's protocol is not encrypted, so think
twice before you forward its ports from the internet. Ports: 16757 to 16759 on the master; 16757, 16758, 16769,
16800 (TCP and UDP) and 16801 on the worker.
