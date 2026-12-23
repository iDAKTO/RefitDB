# RefitDB Docker images

Two Dockerfiles build three RefitDB images from the local sources:

- `pkg/docker/Dockerfile`, the main image: RefitDB on Alpine Linux 3.25;
- `pkg/docker/Dockerfile.distroless`: statically linked RefitDB on a
  distroless base image, with no shell and no package manager (see
  [Distroless image](#distroless-image));
- `pkg/docker/Dockerfile.distroless`, target `distroless-compat`: the same
  image with a minimal shell, for Kubernetes deployments that run scripts
  in the RefitDB image, such as an init container that generates the
  configuration (see [Distroless-compat image](#distroless-compat-image)).

Run the build from the root of the repository, so that the whole source
tree is the build context:

```sh
docker build -f pkg/docker/Dockerfile \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t refitdb .

docker build -f pkg/docker/Dockerfile.distroless \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t refitdb:distroless .

docker build -f pkg/docker/Dockerfile.distroless --target distroless-compat \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) \
    -t refitdb:distroless-compat .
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
| `ALPINE_VERSION` | `3.25`     | Alpine Linux release used to build and run RefitDB.      |
| `DISTROLESS_IMAGE` | `gcr.io/distroless/static-debian13:nonroot` | Base image of `Dockerfile.distroless`. |
| `BUSYBOX_VERSION` | `1.38.0`  | BusyBox release of the `distroless-compat` image.      |
| `BUSYBOX_SHA256` | (of 1.38.0) | SHA-256 of `busybox-<version>.tar.bz2`: change it with the version. |
| `GIT_SHA1`       | `00000000` | Git revision reported by `refitdb-server --version`.     |
| `GIT_DIRTY`      | `0`        | Non-zero when the tree had local changes (`sha=...:1`). |

The build context has no `.git` directory, so the revision has to be given
with these arguments.

## What the image contains

RefitDB is built with TLS support (`BUILD_TLS=yes`) and the FLASH storage
provider (`ENABLE_FLASH=yes`, RocksDB).

- `refitdb-server`, `refitdb-sentinel`, `refitdb-check-rdb`, `refitdb-check-aof`,
  `refitdb-cli`, `refitdb-benchmark` and
  `refitdb-diagnostic-tool` in `/usr/local/bin`.
- `/etc/refitdb/refitdb.conf`, the default configuration adapted to containers:
  no daemonization, logs on stdout, data in `/data`, protected mode off and
  no `bind` restriction.
- `/data` (a volume) for RDB and AOF files and `/flash` for the FLASH
  storage provider, both owned by the `refitdb` user (uid 999).
- `/usr/share/doc/refitdb/`: the RefitDB license (`COPYING`) and, in `deps/`,
  the licenses of the dependencies linked into the binaries (see
  `deps/README.md`). The other libraries are Alpine packages: `apk info -a
  <package>` gives their license.

The default command is `refitdb-server /etc/refitdb/refitdb.conf`. The entrypoint
runs the server as the `refitdb` user, and:

- prepends `refitdb-server` when the first argument is an option (`--port 7777`)
  or a `.conf` file;
- adds `--requirepass "$REFITDB_PASSWORD"` when the `REFITDB_PASSWORD` variable
  is set.

```sh
docker run -d -p 6379:6379 -v refitdb-data:/data refitdb
docker run -d -e REFITDB_PASSWORD=secret refitdb
docker run -d refitdb refitdb-server /etc/refitdb/refitdb.conf --storage-provider flash /flash
```

## Distroless image

`Dockerfile.distroless` builds RefitDB with the same options, but links it
statically (musl, `REFITDB_LDFLAGS=-static`) and runs it on
`gcr.io/distroless/static-debian13:nonroot`. The image has no shell, no
package manager and no libraries besides RefitDB, which reduces its attack
surface. It is not much smaller than the Alpine image: the static binaries
include OpenSSL and the C++ runtime.

It differs from the Alpine image in these ways:

- it contains `refitdb-server` (with `refitdb-sentinel`, `refitdb-check-rdb` and
  `refitdb-check-aof`) and `refitdb-cli` only;
- the entrypoint is only [tini](https://github.com/krallin/tini), which runs
  as PID 1, forwards signals and reaps orphaned processes, as in the Alpine
  image. The command must start with `refitdb-server`: without an entrypoint
  script, options or a `.conf` file alone do not work:
  `docker run refitdb:distroless refitdb-server /etc/refitdb/refitdb.conf --port 7777`;
- `REFITDB_PASSWORD` is not supported, there is no entrypoint script: use
  `--requirepass` or a configuration file;
- the server runs as the `nonroot` user (uid 65532), which owns `/data` and
  `/flash`; nothing adjusts the ownership of mounted volumes;
- modules cannot be loaded (`loadmodule`, `MODULE LOAD`): a static binary
  cannot use `dlopen`.
- the system libraries linked into the binaries (musl, OpenSSL, zlib...)
  have their licenses in `/usr/share/doc/refitdb/system/`, copied from
  `pkg/docker/licenses/`.

## Distroless-compat image

The `distroless-compat` target of `Dockerfile.distroless` is the distroless
image plus a minimal shell. Some Kubernetes deployments need one in the
RefitDB image itself, for example:

- an init container that generates `refitdb.conf` from environment
  variables, a ConfigMap or a Secret (password, `replicaof` address of the
  other pods, `server-threads` from the CPU limit...) into a shared
  `emptyDir` volume;
- a startup script (`command: ["/bin/sh", "-c", ...]`) that adjusts the
  configuration before running `refitdb-server`;
- probes or `kubectl exec` sessions that run small scripts.

Everything else is the same as in the distroless image: `tini` entrypoint,
`nonroot` user, no `REFITDB_PASSWORD`, no modules. Kubernetes `args` replaces
the default command and keeps `tini`; `command` replaces the entrypoint.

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
RefitDB container that reads it:

```yaml
spec:
  securityContext:
    fsGroup: 65532
  initContainers:
    - name: config
      image: refitdb:distroless-compat
      command: ["/bin/sh", "-c"]
      args:
        - |
          set -eu
          cat > /config/refitdb.conf <<EOF
          include /etc/refitdb/refitdb.conf
          requirepass ${REFITDB_PASSWORD}
          server-threads $(nproc)
          EOF
      env:
        - name: REFITDB_PASSWORD
          valueFrom:
            secretKeyRef: {name: refitdb, key: password}
      volumeMounts:
        - {name: config, mountPath: /config}
  containers:
    - name: refitdb
      image: refitdb:distroless-compat
      args: ["refitdb-server", "/config/refitdb.conf"]
      volumeMounts:
        - {name: config, mountPath: /config}
        - {name: data, mountPath: /data}
  volumes:
    - {name: config, emptyDir: {}}
```

A shell makes the image easier to misuse if an attacker gets to run
commands in it, even without networking applets: `refitdb-cli` is a network
client, and a file written to `/data` could be executed. Where the shell is
not needed, use the distroless image. Otherwise, restrict what the pod can
do: a NetworkPolicy that limits egress, `readOnlyRootFilesystem: true`,
`allowPrivilegeEscalation: false` and dropped capabilities.

### BusyBox license

BusyBox is distributed under the GPL version 2. It is a separate program:
RefitDB does not link it, and its license does not apply to RefitDB. The image
ships, in `/usr/share/doc/refitdb/busybox/`, its license, the unmodified
source release (`busybox-<version>.tar.bz2`), the security fixes applied to it
(`busybox-patches/`), the configuration
(`busybox.config` and the resulting full `busybox-<version>.config`), the
build script and a `README.md` explaining how to rebuild it, so that the
image itself provides the complete corresponding source the GPL requires.
Keep them when redistributing the image. The musl library linked into
BusyBox has its license in `/usr/share/doc/refitdb/system/`.

To upgrade BusyBox, change `BUSYBOX_VERSION` and `BUSYBOX_SHA256` in
`Dockerfile.distroless` (the checksum is published next to the release),
remove from `busybox-patches/` the fixes that the release includes (see
[below](#busybox-vulnerabilities-patched-by-hand)), then check
that `build-busybox.sh` still applies every option of `busybox.config` and run
`test-image.sh` on the image. Alpine Linux
packages the same release with security patches: check the BusyBox
security advisories of the applets above before each release of the
image.

### BusyBox vulnerabilities patched by hand

No BusyBox release fixes these vulnerabilities of 1.38.0 yet. We patch them
ourselves: `build-busybox.sh` applies the patches of `busybox-patches/`, taken
from the Debian package 1:1.38.0-3, to the official source before building it.

| Vulnerability  | Applet | Problem                               | Patch  |
|----------------|--------|---------------------------------------|--------|
| CVE-2026-38754 | `ash`  | out-of-bounds read                    | `0001` |
| CVE-2026-38755 | `ash`  | stack overflow, endless recursion     | `0002` |
| CVE-2026-38752 | `awk`  | stack overflow, endless recursion     | `0003` |
| CVE-2026-38753 | `awk`  | use-after-free                        | `0004` |
| CVE-2023-42366 | `awk`  | read past the end of an invalid regex | `0005` |

The binary still reports version 1.38.0, so scanners that only read the version,
such as Grype, keep listing these vulnerabilities: they are false positives on
the images built with the patches. Remove each patch, and its line here, once
`BUSYBOX_VERSION` is a release that includes the fix.

## Testing an image

`pkg/docker/test-image.sh` runs a few smoke tests against an image: server
startup, non-root user, persistence in `/data` across restarts, FLASH
storage provider and the license files, plus `REFITDB_PASSWORD` on the
Alpine image and, on the `distroless-compat` image, the BusyBox applet list,
`timeout` and a configuration generated by a shell script as an init
container would do it.

```sh
pkg/docker/test-image.sh refitdb $(git rev-parse --short=8 HEAD)
pkg/docker/test-image.sh refitdb:distroless $(git rev-parse --short=8 HEAD)
pkg/docker/test-image.sh refitdb:distroless-compat $(git rev-parse --short=8 HEAD)
```

## Published images

The "Packages and images" workflow (`.github/workflows/packages.yml`)
builds the three images on every push, tests them with `test-image.sh`,
scans them with Trivy and pushes those that pass both to the GitHub
container registry, as `ghcr.io/<owner>/refitdb` (the owner of the
repository, in lowercase):

| Image               | Tags                                                       |
|---------------------|------------------------------------------------------------|
| Alpine              | `<name>`, `sha-<commit>`                                   |
| distroless          | `<name>-distroless`, `sha-<commit>-distroless`             |
| distroless-compat   | `<name>-distroless-compat`, `sha-<commit>-distroless-compat` |

`<name>` is the version of a release (`7.0.0-beta.1` for the git tag
`v7.0.0-beta.1`), or the name of a branch: `main`, `release-7.0`. There is no
`latest` tag: always give one. The images of the branches are development
builds: use those of a release in production.

`<commit>` is the abbreviated commit hash (8 characters), and a `/` in a
branch name becomes `-`. The workflow also runs every week, so that the
images of the main branch get the fixes of their base images.
