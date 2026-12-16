#!/bin/sh
# Build a static BusyBox with only the options of a configuration fragment
# and install it, with one symbolic link per applet, into the usr/bin
# directory of a root tree. Used by the distroless-compat target of
# pkg/docker/Dockerfile.distroless.
#
# Usage: build-busybox.sh <busybox-source-dir> <config-fragment> <rootfs>
#
# BusyBox's "make allnoconfig" ignores KCONFIG_ALLCONFIG, so the fragment
# is applied by hand: allnoconfig writes every option as disabled, the
# fragment enables some of them and oldconfig checks the dependencies. As
# every option is already set, oldconfig enables nothing on its own; the
# script fails if it disabled an option of the fragment.
#
# The distroless base image has a merged /usr (/bin is a symbolic link to
# usr/bin), so the applets go to usr/bin: a bin directory in the copied tree
# cannot replace that link. /bin/sh still works through it.
set -eu

SRC=$1
FRAGMENT=$(realpath "$2")
mkdir -p "$3/usr/bin"
ROOTFS=$(realpath "$3")

cd "$SRC"
make allnoconfig > /dev/null
grep -E '^CONFIG_[A-Z0-9_]+=' "$FRAGMENT" | while IFS='=' read -r name value; do
    sed -i -e "s/^# $name is not set\$/$name=$value/" \
           -e "s/^$name=.*/$name=$value/" .config
done
yes '' | make oldconfig > /dev/null
# Kconfig only regenerates include/autoconf.h when .config is newer.
sleep 1

missing=$(grep -E '^CONFIG_[A-Z0-9_]+=' "$FRAGMENT" | grep -vxF -f .config || true)
if [ -n "$missing" ]; then
    echo "BusyBox options not applied (unknown name or missing dependency):" >&2
    echo "$missing" >&2
    exit 1
fi

make -j"$(nproc)" busybox > /dev/null
if readelf -l busybox | grep -q INTERP; then
    echo "busybox is not statically linked" >&2
    exit 1
fi

install -m 755 busybox "$ROOTFS/usr/bin/busybox"
# Applet names include "[" and "[[": no globbing.
set -f
for applet in $(./busybox --list); do
    [ "$applet" = busybox ] || ln -s busybox "$ROOTFS/usr/bin/$applet"
done
