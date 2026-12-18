#!/bin/sh
# Build the RefitDB binary DEB packages for the Debian or Ubuntu release this
# script runs on, as root, for example in a container of that release (the CI
# does so). Unlike deb-buildsource.sh, it needs no pbuilder chroot and builds
# no source package. Versions and changelog entries follow deb-buildsource.sh.
#
# Usage: pkg/deb/build-binary-packages.sh <output-dir>
#
# Run from the root of the sources, with the deps/rocksdb submodule checked
# out. The sources are copied first: the build does not modify them.
set -eu

OUT=${1:?usage: $0 <output-dir>}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

. /etc/os-release
codename=${VERSION_CODENAME:?no VERSION_CODENAME in /etc/os-release}
case "$ID" in
debian) distname=+deb${VERSION_ID%%.*}u1 ;;
ubuntu) distname=~${codename}1 ;;
*) echo "unsupported distribution: $ID" >&2; exit 1 ;;
esac
case "$codename" in
xenial|stretch) debian_dir=pkg/deb/debian_dh9 ;;
*) debian_dir=pkg/deb/debian ;;
esac

version=$(sed -n 's/^#define REFITDB_REAL_VERSION "\(.*\)"$/\1/p' src/version.h)
majorv=$(printf %.1s "$version")
build=1

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends ca-certificates dpkg-dev

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/refitdb"
tar --exclude=./.git -cf - . | tar -C "$work/refitdb" -xf -
cd "$work/refitdb"

rm -rf debian
cp -r "$debian_dir" debian
{
    printf 'refitdb (%s:%s-%s%s) %s; urgency=medium\n\n' \
        "$majorv" "$version" "$build" "$distname" "$codename"
    printf '  * %s build from the RefitDB sources.\n\n' "$version"
    printf ' -- iDAKTO <contact@idakto.com>  %s\n\n' "$(date -R)"
    cat pkg/deb/master_changelog
} > debian/changelog
sed -i -e "s/distribution_placeholder/$distname/g" \
       -e "s/codename_placeholder/$codename/g" debian/changelog

apt-get build-dep -y .
DEB_BUILD_OPTIONS="nocheck parallel=$(nproc)" dpkg-buildpackage -b -us -uc

cp ../*.deb "$OUT/"
ls -l "$OUT"
