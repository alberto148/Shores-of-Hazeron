# Shores of Hazeron

C++/Qt 5 game. The README describes the code. CMake builds the servers and the game clients for Linux.

## Build and check

```bash
deploy/setup-build.sh        # once per machine, as root: installs the build packages
cmake -S . -B build -G Ninja && cmake --build build --target servers clients AuLoginTest
```

`docker/README.md` covers client packages. To check a change, start the servers and log in:
`docker compose up --build --wait`, then
`docker compose run --rm login-test`. GitHub Actions does the same on every pull request.

## Where work happens

- **Cloud agents** clone from GitHub, work on their own branch and open a pull request.
- **`hazeron-dev`**, a container on the homelab cluster, is for work that needs running servers. Use one git worktree
  per job. `deploy/lxc/dev-servers.sh` runs that worktree on private servers inside `hazeron-dev`.
- **`hazeron-master` and `hazeron-worker`** are live. `deploy/lxc/deploy.sh` updates them and disconnects players, so
  deploy only what is merged unless Alberto asks for more. See `deploy/lxc/README.md`.
- Cloud agents can't reach the homelab. If a change needs checking there, say so in the pull request.

## Rules

- The production settings are the defaults in the code. Read new settings from the environment and keep the old value
  as the default.
- Code taken from OpenShores may only be used in Shores of Hazeron or a game derived from it. Keep its notices.
