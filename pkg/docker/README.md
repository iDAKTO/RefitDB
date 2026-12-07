# KeyDB Docker image

`pkg/docker/Dockerfile` builds a KeyDB image from the local sources, on
Alpine Linux 3.25. Run the build from the root of the repository, so that
the whole source tree is the build context:

```sh
docker build -f pkg/docker/Dockerfile \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t keydb .
```

`pkg/docker/Dockerfile.dockerignore` keeps the `.git` directory, the tests
and any local build artifacts out of the build context: the image is always
built from a clean tree.

## Build arguments

| Argument         | Default    | Description                                            |
|------------------|------------|--------------------------------------------------------|
| `ALPINE_VERSION` | `3.25`     | Alpine Linux release used to build and run KeyDB.      |
| `GIT_SHA1`       | `00000000` | Git revision reported by `keydb-server --version`.     |
| `GIT_DIRTY`      | `0`        | Non-zero when the tree had local changes (`sha=...:1`). |

The build context has no `.git` directory, so the revision has to be given
with these arguments.

## What the image contains

KeyDB is built with TLS support (`BUILD_TLS=yes`) and the FLASH storage
provider (`ENABLE_FLASH=yes`, RocksDB). The message of the day is disabled
(`NO_MOTD=yes`), so the server makes no network request at startup.

- `keydb-server`, `keydb-sentinel`, `keydb-check-rdb`, `keydb-check-aof`,
  `keydb-cli` (also available as `redis-cli`), `keydb-benchmark` and
  `keydb-diagnostic-tool` in `/usr/local/bin`.
- `/etc/keydb/keydb.conf`, the default configuration adapted to containers:
  no daemonization, logs on stdout, data in `/data`, protected mode off and
  no `bind` restriction.
- `/data` (a volume) for RDB and AOF files and `/flash` for the FLASH
  storage provider, both owned by the `keydb` user (uid 999).

The default command is `keydb-server /etc/keydb/keydb.conf`. The entrypoint
runs the server as the `keydb` user, and:

- prepends `keydb-server` when the first argument is an option (`--port 7777`)
  or a `.conf` file;
- adds `--requirepass "$KEYDB_PASSWORD"` when the `KEYDB_PASSWORD` variable
  is set.

```sh
docker run -d -p 6379:6379 -v keydb-data:/data keydb
docker run -d -e KEYDB_PASSWORD=secret keydb
docker run -d keydb keydb-server /etc/keydb/keydb.conf --storage-provider flash /flash
```

## Testing an image

`pkg/docker/test-image.sh` runs a few smoke tests against an image: server
startup, non-root user, persistence in `/data` across restarts, FLASH
storage provider and `KEYDB_PASSWORD`.

```sh
pkg/docker/test-image.sh keydb $(git rev-parse --short=8 HEAD)
```
