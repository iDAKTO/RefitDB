#!/bin/sh
# Build RefitDB and its RPM package on the Enterprise Linux 9 compatible
# system this script runs on (Rocky Linux, AlmaLinux...), as root, for
# example in a container (the CI does so). It installs the build
# dependencies, builds the binaries with TLS and FLASH support and runs
# generate_rpms.sh on them.
#
# Usage: pkg/rpm/build-packages.sh <output-dir>
#
# Run from the root of the sources, with the deps/rocksdb submodule checked
# out. The sources are copied first: the build does not modify them.
set -eu

OUT=${1:?usage: $0 <output-dir>}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

# snappy-devel comes from the CRB repository.
dnf install -y dnf-plugins-core
dnf config-manager --set-enabled crb
dnf install -y gcc gcc-c++ make perl which diffutils findutils tar rpm-build \
    libatomic openssl-devel systemd-devel libuuid-devel zlib-devel bzip2-devel \
    lz4-devel libzstd-devel snappy-devel

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/refitdb"
tar --exclude=./.git -cf - . | tar -C "$work/refitdb" -xf -
cd "$work/refitdb"

make distclean
make -j"$(nproc)" BUILD_TLS=yes ENABLE_FLASH=yes USE_SYSTEMD=yes

mkdir -p pkg/rpm/rpm_files_generated
pkg/rpm/generate_rpms.sh
cp pkg/rpm/rpm_files_generated/*.rpm "$OUT/"
ls -l "$OUT"
