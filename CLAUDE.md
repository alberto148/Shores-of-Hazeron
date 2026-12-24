# Shores of Hazeron

C++/Qt 5 game. The README describes the code. The servers build on Linux with CMake; the client has no CMake build yet.

## Build and check

```bash
deploy/setup-build.sh        # once per machine, as root: installs the build packages
cmake -S . -B build -G Ninja && cmake --build build --target servers AuLoginTest
```

A full build is 528 steps. To check a change, start the servers and log in: `docker compose up --build --wait`, then
`docker compose run --rm login-test`. GitHub Actions does the same on every pull request.

## Where work happens

- **Cloud agents** clone from GitHub, work on their own branch and open a pull request.
- **`hazeron-dev`**, a container on the homelab cluster, is for work that needs the running servers. Use one git
  worktree per job. `deploy/lxc/deploy.sh` puts that worktree on `hazeron-master` and `hazeron-worker`, which are
  development servers too, so deploy any branch to try it. Other jobs share those two servers. Ask Alberto before
  deleting the universe. See `deploy/lxc/README.md`.
- Cloud agents can't reach the homelab. If a change needs checking there, say so in the pull request.

## Rules

- The production settings are the defaults in the code. Read new settings from the environment and keep the old value
  as the default.
- Code taken from OpenShores may only be used in Shores of Hazeron or a game derived from it. Keep its notices.
