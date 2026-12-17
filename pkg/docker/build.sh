#!/bin/sh
# Build KeyDB for the Docker images and install it, with its configuration,
# into the staging directory /out. Run from the root of the sources, inside
# the build stage of pkg/docker/Dockerfile or Dockerfile.distroless.
# Arguments are extra make flags.
set -eux

OUT=/out

# Disable protected mode as it relates to docker.
grep -E '^ *createBoolConfig[(]"protected-mode",.*, *1 *,.*[)],$' src/config.cpp
sed -ri 's!^( *createBoolConfig[(]"protected-mode",.*, *)1( *,.*[)],)$!\10\2!' src/config.cpp
grep -E '^ *createBoolConfig[(]"protected-mode",.*, *0 *,.*[)],$' src/config.cpp

# make install needs the same flags, or it rebuilds everything.
set -- BUILD_TLS=yes ENABLE_FLASH=yes "$@"
make distclean
make -j"$(nproc)" "$@"
make install "$@" PREFIX="$OUT/usr/local"
install -m 755 src/refitdb-diagnostic-tool "$OUT/usr/local/bin/"
strip "$OUT/usr/local/bin/refitdb-server" "$OUT/usr/local/bin/refitdb-cli" \
      "$OUT/usr/local/bin/refitdb-benchmark" "$OUT/usr/local/bin/refitdb-diagnostic-tool"
ln -s refitdb-cli "$OUT/usr/local/bin/redis-cli"

# Configuration adapted to containers.
mkdir -p "$OUT/etc/keydb"
sed -e 's/^\(daemonize .*\)$/# \1/' \
    -e 's/^\(dir .*\)$/# \1\ndir \/data/' \
    -e 's/^\(logfile .*\)$/# \1/' \
    -e 's/protected-mode yes/protected-mode no/g' \
    -e 's/^\(bind .*\)$/# \1/' \
    refitdb.conf > "$OUT/etc/keydb/keydb.conf"
ln -s keydb.conf "$OUT/etc/keydb/redis.conf"

# Ship the licenses of KeyDB, of the third-party code embedded in it and of
# the dependencies linked into the binaries, as their licenses require for
# binary distributions (see deps/README.md).
DOC="$OUT/usr/share/doc/keydb"
install -D -m 644 COPYING "$DOC/COPYING"
install -D -m 644 THIRD-PARTY-NOTICES "$DOC/THIRD-PARTY-NOTICES"
for f in concurrentqueue/LICENSE.md hdr_histogram/COPYING.txt hdr_histogram/LICENSE.txt \
         hiredis/COPYING jemalloc/COPYING linenoise/LICENSE lua/COPYRIGHT \
         rocksdb/LICENSE.Apache rocksdb/LICENSE.leveldb; do
    install -D -m 644 "deps/$f" "$DOC/deps/$f"
done

install -m 755 pkg/docker/docker-entrypoint.sh "$OUT/usr/local/bin/"
