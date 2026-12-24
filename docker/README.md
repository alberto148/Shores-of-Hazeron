# Running the servers locally

You need Docker with Compose. From the top of the repository:

```bash
docker compose up --build --wait
```

This builds the login, mail and scene servers from this source, creates the PostgreSQL databases from
`shell.scripts/*.sql`, and starts everything on one machine. The first build compiles the whole server
source. Later builds only recompile what changed.

It creates one player account, `local`, with the password `local`. To check that the servers accept it:

```bash
docker compose run --rm login-test
```

The test uses the game client's own login code. It uses host networking, which Docker Desktop has off by
default (Settings > Resources > Network).

| Command | What it does |
| --- | --- |
| `docker compose ps` | Shows whether each server is healthy |
| `docker compose logs -f scene-worker` | Follows one server's log |
| `docker compose down` | Stops everything and keeps the universe |
| `docker compose down --volumes` | Stops everything and deletes the universe |

## Settings

Set these in the environment or in a `.env` file next to `compose.yaml`.

| Setting | Default | Purpose |
| --- | --- | --- |
| `BIND_ADDRESS` | `127.0.0.1` | Address of this machine that the game ports listen on |
| `PUBLIC_HOST` | `127.0.0.1` | Address that clients are told to connect to |
| `LOCAL_PLAYER_NAME`, `LOCAL_PLAYER_PASSWORD` | `local`, `local` | The player account |
| `AU_DB_PASSWORD`, `AU_DB_OWNER_PASSWORD` | `Gold`, `Light` | Database passwords |
| `SERVER_LOGIN_PASSWORD` | `Au*Server` | Password the scene servers log in with |
| `POSTGRES_PASSWORD` | `hazeron-local` | PostgreSQL administrator password |

The passwords and the player account are written when the database is first created. To change them later,
delete the universe first. The defaults are the ones published in the original source, so change all of them
before you let anyone else connect. The game's protocol is not encrypted.

Ports: 16757 to 16759 (login, mail and scene masters), 16767 to 16769 (login worker, mail worker, scene
manager), 16800 (scene worker, TCP and UDP) and 16801 (chat).

## Stopping

The servers save the universe before they exit, so let `docker compose down` finish. The scene master normally
warns players for 3 minutes first. The image skips that. To bring it back, change the first line of
[shutdown.conf](shutdown.conf) to the number of seconds and rebuild.

## Building without Docker

On Ubuntu 22.04, install the packages listed in the `toolchain` stage of [Dockerfile](Dockerfile), then:

```bash
cmake -S . -B build -G Ninja
cmake --build build --target servers
```

## Where this comes from

The CMake helpers, the image, the Compose layout, the database setup and the server changes for containers are
adapted from [OpenShores](https://github.com/Open-Shores/OpenShoresMain), at commit `063e763`. OpenShores
allows its additions to be used only as part of Shores of Hazeron or a game derived from it. See
[LICENSE](../LICENSE).
