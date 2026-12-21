# syntax=docker/dockerfile:1
#
# RefitDB Docker image on Alpine Linux, built from the local sources.
# Run from the root of the repository:
#
#   docker build -f pkg/docker/Dockerfile -t refitdb .
#
# Dockerfile.distroless builds a variant with no shell. See
# pkg/docker/README.md for the build arguments and the differences between
# the two images.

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

RUN pkg/docker/build.sh

FROM alpine:${ALPINE_VERSION}
# add our user and group first to make sure their IDs get assigned consistently, regardless of whatever dependencies get added
RUN addgroup -S -g 1000 refitdb && adduser -S -G refitdb -u 999 refitdb
# Upgrade the packages of the base image (busybox, musl, ...): the Alpine
# image is not rebuilt for every security fix of its packages.
RUN apk upgrade --no-cache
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
        chown refitdb:refitdb /data /flash; \
        refitdb-server --version
VOLUME /data
WORKDIR /data
ENTRYPOINT ["tini", "--", "docker-entrypoint.sh"]
EXPOSE 6379
CMD ["refitdb-server", "/etc/refitdb/refitdb.conf"]
