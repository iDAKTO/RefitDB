# KeyDB Docker images

Two Dockerfiles build three KeyDB images from the local sources:

- `pkg/docker/Dockerfile`, the main image: KeyDB on Alpine Linux 3.25;
- `pkg/docker/Dockerfile.distroless`: statically linked KeyDB on a
  distroless base image, with no shell and no package manager (see
  [Distroless image](#distroless-image));
- `pkg/docker/Dockerfile.distroless`, target `distroless-compat`: the same
  image with a minimal shell, for Kubernetes deployments that run scripts
  in the KeyDB image, such as an init container that generates the
  configuration (see [Distroless-compat image](#distroless-compat-image)).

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

docker build -f pkg/docker/Dockerfile.distroless --target distroless-compat \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t keydb:distroless-compat .
```

The two distroless images share their build stages: building both costs
little more than building one. Without `--target`, `Dockerfile.distroless`
builds the image without a shell.

`Dockerfile.dockerignore` and `Dockerfile.distroless.dockerignore` keep the
`.git` directory, the tests and any local build artifacts out of the build
context: the images are always built from a clean tree.

## Build arguments

| Argument         | Default    | Description                                            |
|------------------|------------|--------------------------------------------------------|
| `ALPINE_VERSION` | `3.25`     | Alpine Linux release used to build and run KeyDB.      |
| `DISTROLESS_IMAGE` | `gcr.io/distroless/static-debian13:nonroot` | Base image of `Dockerfile.distroless`. |
| `BUSYBOX_VERSION` | `1.38.0`  | BusyBox release of the `distroless-compat` image.      |
| `BUSYBOX_SHA256` | (of 1.38.0) | SHA-256 of `busybox-<version>.tar.bz2`: change it with the version. |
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

## Distroless-compat image

The `distroless-compat` target of `Dockerfile.distroless` is the distroless
image plus a minimal shell. Some Kubernetes deployments need one in the
KeyDB image itself, for example:

- an init container that generates `keydb.conf` from environment
  variables, a ConfigMap or a Secret (password, `replicaof` address of the
  other pods, `server-threads` from the CPU limit...) into a shared
  `emptyDir` volume;
- a startup script (`command: ["/bin/sh", "-c", ...]`) that adjusts the
  configuration before running `keydb-server`;
- probes or `kubectl exec` sessions that run small scripts.

Everything else is the same as in the distroless image: entrypoint
`keydb-server`, `nonroot` user, no `KEYDB_PASSWORD`, no modules. Kubernetes
`command` replaces the entrypoint, so `/bin/sh` can be used directly.

The shell is [BusyBox](https://busybox.net) 1.38.0, linked statically
against musl and built with only the applets listed in
`pkg/docker/busybox.config` (by `pkg/docker/build-busybox.sh`):

- shell: `sh` (`ash`, with the bash extensions `[[ ]]`, `${var/a/b}`,
  `${var:offset:length}`; `if`, `for`, `while`, `case`, functions and
  `$(( ))` are part of the shell), `test`/`[`/`[[`, `true`, `false`;
- files: `basename`, `cat`, `chmod`, `cp`, `df`, `dirname`, `du`, `find`,
  `ln`, `ls`, `mkdir`, `mktemp`, `mv`, `pwd`, `readlink`, `realpath`,
  `rm`, `rmdir`, `stat`, `touch`;
- text: `awk`, `base64`, `cut`, `echo`, `expr`, `grep` (`egrep`, `fgrep`),
  `head`, `printf`, `sed`, `seq`, `sha256sum`, `sort`, `tail`, `tee`, `tr`,
  `uniq`, `wc`, `xargs`;
- processes and environment: `date`, `env`, `id`, `kill`, `nproc`, `ps`,
  `sleep`, `timeout`.

There is on purpose no networking applet (`wget`, `nc`, `telnet`, `ping`,
`nslookup`, `ip`...), no package manager and nothing that changes
privileges or mounts file systems (`su`, `mount`...). `test-image.sh` fails
if the applet list differs from the one above. `envsubst` and `hostname`
are not available: use a here-document or `sed`, and `$HOSTNAME`.

Example of an init container that writes the configuration, then of the
KeyDB container that reads it:

```yaml
spec:
  securityContext:
    fsGroup: 65532
  initContainers:
    - name: config
      image: keydb:distroless-compat
      command: ["/bin/sh", "-c"]
      args:
        - |
          set -eu
          cat > /config/keydb.conf <<EOF
          include /etc/keydb/keydb.conf
          requirepass ${KEYDB_PASSWORD}
          server-threads $(nproc)
          EOF
      env:
        - name: KEYDB_PASSWORD
          valueFrom:
            secretKeyRef: {name: keydb, key: password}
      volumeMounts:
        - {name: config, mountPath: /config}
  containers:
    - name: keydb
      image: keydb:distroless-compat
      args: ["/config/keydb.conf"]
      volumeMounts:
        - {name: config, mountPath: /config}
        - {name: data, mountPath: /data}
  volumes:
    - {name: config, emptyDir: {}}
```

A shell makes the image easier to misuse if an attacker gets to run
commands in it, even without networking applets: `keydb-cli` is a network
client, and a file written to `/data` could be executed. Where the shell is
not needed, use the distroless image. Otherwise, restrict what the pod can
do: a NetworkPolicy that limits egress, `readOnlyRootFilesystem: true`,
`allowPrivilegeEscalation: false` and dropped capabilities.

### BusyBox license

BusyBox is distributed under the GPL version 2. It is a separate program:
KeyDB does not link it, and its license does not apply to KeyDB. The image
ships, in `/usr/share/doc/keydb/busybox/`, its license, the unmodified
source release (`busybox-<version>.tar.bz2`), the configuration
(`busybox.config` and the resulting full `busybox-<version>.config`), the
build script and a `README.md` explaining how to rebuild it, so that the
image itself provides the complete corresponding source the GPL requires.
Keep them when redistributing the image. The musl library linked into
BusyBox has its license in `/usr/share/doc/keydb/system/`.

To upgrade BusyBox, change `BUSYBOX_VERSION` and `BUSYBOX_SHA256` in
`Dockerfile.distroless` (the checksum is published next to the release),
then check that `build-busybox.sh` still applies every option of
`busybox.config` and run `test-image.sh` on the image. Alpine Linux
packages the same release with security patches: check the BusyBox
security advisories of the applets above before each release of the
image.

## Testing an image

`pkg/docker/test-image.sh` runs a few smoke tests against an image: server
startup, non-root user, persistence in `/data` across restarts, FLASH
storage provider and the license files, plus `KEYDB_PASSWORD` on the
Alpine image and, on the `distroless-compat` image, the BusyBox applet list,
`timeout` and a configuration generated by a shell script as an init
container would do it.

```sh
pkg/docker/test-image.sh keydb $(git rev-parse --short=8 HEAD)
pkg/docker/test-image.sh keydb:distroless $(git rev-parse --short=8 HEAD)
pkg/docker/test-image.sh keydb:distroless-compat $(git rev-parse --short=8 HEAD)
```
