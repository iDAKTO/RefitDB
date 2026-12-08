#!/bin/sh
# Smoke test for the KeyDB Docker images.
#
# Usage: pkg/docker/test-image.sh <image> [expected-git-sha1]
#
# Starts containers from <image> and checks that the server answers, runs
# as a non-root user, keeps its data in /data across restarts and can use
# the FLASH storage provider. When the image has a shell, it also checks
# the KEYDB_PASSWORD variable handled by the entrypoint script.
set -eu

IMAGE=${1:?usage: $0 <image> [expected-git-sha1]}
EXPECTED_SHA1=${2:-}
PREFIX=keydb-image-test-$$
FAILED=0

cleanup() {
    for c in $(docker ps -aq --filter "name=^$PREFIX"); do
        docker rm -f "$c" > /dev/null
    done
    docker volume rm "$PREFIX-data" > /dev/null 2>&1 || true
}
trap cleanup EXIT

pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILED=1; }

# The distroless variant has no shell: its entrypoint is keydb-server itself.
if docker run --rm --entrypoint /bin/sh "$IMAGE" -c true > /dev/null 2>&1; then
    HAS_SHELL=1
    SERVER="keydb-server"
else
    HAS_SHELL=0
    SERVER=""
fi

# Wait until the server in container $1 answers PING (extra keydb-cli
# arguments may follow).
wait_ready() {
    c=$1; shift
    i=0
    while [ $i -lt 50 ]; do
        if [ "$(docker exec "$c" keydb-cli "$@" ping 2> /dev/null)" = "PONG" ]; then
            return 0
        fi
        i=$((i + 1))
        sleep 0.2
    done
    docker logs "$c" 2>&1 | tail -n 20
    return 1
}

cli() {
    c=$1; shift
    docker exec "$c" keydb-cli "$@"
}

# Version and embedded git revision.
version=$(docker run --rm --entrypoint keydb-server "$IMAGE" --version)
echo "# $version"
if [ -n "$EXPECTED_SHA1" ]; then
    case "$version" in
        *"sha=$EXPECTED_SHA1:"*) pass "git revision is $EXPECTED_SHA1" ;;
        *) fail "git revision is $EXPECTED_SHA1" ;;
    esac
fi
case "$version" in
    *malloc=jemalloc*) pass "built with jemalloc" ;;
    *) fail "built with jemalloc" ;;
esac

# License files: KeyDB, the bundled dependencies and, in the statically
# linked image, the system libraries.
licenses="COPYING deps/hiredis/COPYING deps/jemalloc/COPYING deps/linenoise/LICENSE
    deps/lua/COPYRIGHT deps/concurrentqueue/LICENSE.md deps/hdr_histogram/LICENSE.txt
    deps/rocksdb/LICENSE.Apache deps/rocksdb/LICENSE.leveldb"
if [ "$HAS_SHELL" = 0 ]; then
    licenses="$licenses system/README.md system/musl/COPYRIGHT system/openssl/LICENSE.txt
        system/zlib/LICENSE system/zstd/LICENSE system/lz4/LICENSE system/snappy/COPYING
        system/bzip2/LICENSE system/libunwind/LICENSE system/xz/COPYING.0BSD
        system/libuuid/COPYING system/libucontext/LICENSE system/gcc/COPYING.RUNTIME"
fi
c=$(docker create --name "$PREFIX-files" "$IMAGE")
files=$(docker export "$c" | tar -t)
docker rm "$c" > /dev/null
missing=""
for f in $licenses; do
    echo "$files" | grep -qx "usr/share/doc/keydb/$f" || missing="$missing $f"
done
[ -z "$missing" ] && pass "license files are shipped" \
    || fail "license files are shipped (missing:$missing)"

# Default command: the server starts with /etc/keydb/keydb.conf.
docker volume create "$PREFIX-data" > /dev/null
c=$(docker run -d --name "$PREFIX-main" -v "$PREFIX-data:/data" "$IMAGE")
if wait_ready "$c"; then pass "server answers PING"; else fail "server answers PING"; fi

[ "$(cli "$c" set foo bar)" = "OK" ] && [ "$(cli "$c" get foo)" = "bar" ] \
    && pass "SET and GET" || fail "SET and GET"

[ "$(cli "$c" config get dir | tail -n 1)" = "/data" ] \
    && pass "data directory is /data" || fail "data directory is /data"

[ "$(cli "$c" config get protected-mode | tail -n 1)" = "no" ] \
    && pass "protected mode is off" || fail "protected mode is off"

user=$(docker top "$c" -o pid,user,args | awk '$3 ~ /keydb-server$/ { print $2; exit }')
[ -n "$user" ] && [ "$user" != "root" ] && [ "$user" != "0" ] \
    && pass "server runs as a non-root user ($user)" || fail "server runs as a non-root user ($user)"

# Data persists in the /data volume across container restarts.
cli "$c" save > /dev/null
docker restart "$c" > /dev/null
if wait_ready "$c" && [ "$(cli "$c" get foo)" = "bar" ]; then
    pass "data persists across restarts"
else
    fail "data persists across restarts"
fi
docker rm -f "$c" > /dev/null

# FLASH storage provider (RocksDB) in /flash.
c=$(docker run -d --name "$PREFIX-flash" "$IMAGE" $SERVER /etc/keydb/keydb.conf \
    --storage-provider flash /flash)
if wait_ready "$c" && [ "$(cli "$c" set foo bar)" = "OK" ] && [ "$(cli "$c" get foo)" = "bar" ]; then
    pass "FLASH storage provider"
else
    fail "FLASH storage provider"
fi
docker rm -f "$c" > /dev/null

# KEYDB_PASSWORD is handled by the entrypoint script, which needs a shell.
if [ "$HAS_SHELL" = 1 ]; then
    c=$(docker run -d --name "$PREFIX-auth" -e KEYDB_PASSWORD=secret "$IMAGE")
    if wait_ready "$c" -a secret --no-auth-warning \
        && cli "$c" ping 2>&1 | grep -q NOAUTH; then
        pass "KEYDB_PASSWORD requires authentication"
    else
        fail "KEYDB_PASSWORD requires authentication"
    fi
    docker rm -f "$c" > /dev/null
fi

if [ "$FAILED" = 0 ]; then
    echo "All checks passed for $IMAGE"
else
    echo "Some checks failed for $IMAGE"
fi
exit "$FAILED"
