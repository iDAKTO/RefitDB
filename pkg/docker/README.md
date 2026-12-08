# KeyDB Docker images

Two Dockerfiles build KeyDB images from the local sources:

- `pkg/docker/Dockerfile`, the main image: KeyDB on Alpine Linux 3.25;
- `pkg/docker/Dockerfile.distroless`: statically linked KeyDB on a
  distroless base image, with no shell and no package manager (see
  [Distroless image](#distroless-image)).

Run the build from the root of the repository, so that the whole source
tree is the build context:

```sh
docker build -f pkg/docker/Dockerfile \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t keydb .

docker build -f pkg/docker/Dockerfile.distroless \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t keydb:distroless .
```

`Dockerfile.dockerignore` and `Dockerfile.distroless.dockerignore` keep the
`.git` directory, the tests and any local build artifacts out of the build
context: the images are always built from a clean tree.

## Build arguments

| Argument         | Default    | Description                                            |
|------------------|------------|--------------------------------------------------------|
| `ALPINE_VERSION` | `3.25`     | Alpine Linux release used to build and run KeyDB.      |
| `DISTROLESS_IMAGE` | `gcr.io/distroless/static-debian13:nonroot` | Base image of `Dockerfile.distroless`. |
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
- `/usr/share/doc/keydb/`: the KeyDB license (`COPYING`) and, in `deps/`,
  the licenses of the dependencies linked into the binaries (see
  `deps/README.md`). The other libraries are Alpine packages: `apk info -a
  <package>` gives their license.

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

## Distroless image

`Dockerfile.distroless` builds KeyDB with the same options, but links it
statically (musl, `KEYDB_LDFLAGS=-static`) and runs it on
`gcr.io/distroless/static-debian13:nonroot`. The image has no shell, no
package manager and no libraries besides KeyDB, which reduces its attack
surface. It is not much smaller than the Alpine image: the static binaries
include OpenSSL and the C++ runtime.

It differs from the Alpine image in these ways:

- it contains `keydb-server` (with `keydb-sentinel`, `keydb-check-rdb` and
  `keydb-check-aof`) and `keydb-cli` (also `redis-cli`) only;
- the entrypoint is `keydb-server` itself and the default command is
  `/etc/keydb/keydb.conf`, so arguments replace the configuration file:
  `docker run keydb:distroless /etc/keydb/keydb.conf --port 7777`;
- `KEYDB_PASSWORD` is not supported, there is no entrypoint script: use
  `--requirepass` or a configuration file;
- the server runs as the `nonroot` user (uid 65532), which owns `/data` and
  `/flash`; nothing adjusts the ownership of mounted volumes;
- modules cannot be loaded (`loadmodule`, `MODULE LOAD`): a static binary
  cannot use `dlopen`.
- the system libraries linked into the binaries (musl, OpenSSL, zlib...)
  have their licenses in `/usr/share/doc/keydb/system/`, copied from
  `pkg/docker/licenses/`.

## Testing an image

`pkg/docker/test-image.sh` runs a few smoke tests against an image: server
startup, non-root user, persistence in `/data` across restarts, FLASH
storage provider, `KEYDB_PASSWORD` and the license files.

```sh
pkg/docker/test-image.sh keydb $(git rev-parse --short=8 HEAD)
```
