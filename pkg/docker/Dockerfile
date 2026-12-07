# syntax=docker/dockerfile:1
#
# KeyDB Docker image, built from the local sources.
# Run from the root of the repository:
#
#   docker build -f pkg/docker/Dockerfile -t keydb .
#
# See pkg/docker/README.md for the build arguments.

ARG ALPINE_VERSION=3.25

FROM alpine:${ALPINE_VERSION} AS build
RUN apk add --no-cache \
        bash \
        bzip2-dev \
        coreutils \
        g++ \
        gcc \
        libunwind-dev \
        linux-headers \
        lz4-dev \
        make \
        musl-dev \
        openssl-dev \
        perl \
        pkgconf \
        snappy-dev \
        util-linux-dev \
        zlib-dev \
        zstd-dev
WORKDIR /src
COPY . .
# The build context has no .git directory: take the revision from the
# build arguments instead.
ARG GIT_SHA1=00000000
ARG GIT_DIRTY=0
ENV GIT_SHA1=${GIT_SHA1} GIT_DIRTY=${GIT_DIRTY}
RUN set -eux; \
        # disable protected mode as it relates to docker
        grep -E '^ *createBoolConfig[(]"protected-mode",.*, *1 *,.*[)],$' src/config.cpp; \
        sed -ri 's!^( *createBoolConfig[(]"protected-mode",.*, *)1( *,.*[)],)$!\10\2!' src/config.cpp; \
        grep -E '^ *createBoolConfig[(]"protected-mode",.*, *0 *,.*[)],$' src/config.cpp; \
        make distclean; \
        # MOTD support would fetch a message from api.keydb.dev at startup.
        # make install needs the same flags, or it rebuilds everything.
        flags='BUILD_TLS=yes ENABLE_FLASH=yes NO_MOTD=yes'; \
        make -j"$(nproc)" $flags; \
        make install $flags PREFIX=/out/usr/local; \
        install -m 755 src/keydb-diagnostic-tool /out/usr/local/bin/; \
        strip /out/usr/local/bin/keydb-server /out/usr/local/bin/keydb-cli \
              /out/usr/local/bin/keydb-benchmark /out/usr/local/bin/keydb-diagnostic-tool; \
        ln -s keydb-cli /out/usr/local/bin/redis-cli; \
        # configuration adapted to containers
        mkdir -p /out/etc/keydb; \
        sed -e 's/^\(daemonize .*\)$/# \1/' \
            -e 's/^\(dir .*\)$/# \1\ndir \/data/' \
            -e 's/^\(logfile .*\)$/# \1/' \
            -e 's/protected-mode yes/protected-mode no/g' \
            -e 's/^\(bind .*\)$/# \1/' \
            keydb.conf > /out/etc/keydb/keydb.conf; \
        ln -s keydb.conf /out/etc/keydb/redis.conf; \
        # ship the license, required by the BSD-3 license for binary distributions
        install -D -m 644 COPYING /out/usr/share/doc/keydb/COPYING; \
        install -m 755 pkg/docker/docker-entrypoint.sh /out/usr/local/bin/

FROM alpine:${ALPINE_VERSION}
# add our user and group first to make sure their IDs get assigned consistently, regardless of whatever dependencies get added
RUN addgroup -S -g 1000 keydb && adduser -S -G keydb -u 999 keydb
RUN apk add --no-cache \
        libbz2 \
        libcrypto3 \
        libgcc \
        libssl3 \
        libstdc++ \
        libunwind \
        libuuid \
        lz4-libs \
        snappy \
        su-exec \
        tini \
        zlib \
        zstd-libs
COPY --from=build /out/ /
RUN set -eux; \
        mkdir /data /flash; \
        chown keydb:keydb /data /flash; \
        keydb-server --version
VOLUME /data
WORKDIR /data
ENTRYPOINT ["tini", "--", "docker-entrypoint.sh"]
EXPOSE 6379
CMD ["keydb-server", "/etc/keydb/keydb.conf"]
