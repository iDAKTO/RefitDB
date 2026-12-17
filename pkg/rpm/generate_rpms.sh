#! /bin/bash

### usage sudo ./generate_rpms
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
version=$(grep REFITDB_REAL_VERSION $DIR/../../src/version.h | awk '{ printf $3 }' | tr -d \")
release=1 # by default this will always be 1 for refitdb version structure. If build release version needs to be update you can modify here
arch=$(uname -m)
dist=$(rpm --eval '%{?dist}')

if [[ "$arch" != "aarch64" ]] && [[ "$arch" != "x86_64" ]]; then
	echo "This script is only valid and tested for aarch64 and x86_64 architectures. You are trying to use: $arch"
fi

# remove any old rpm packages
rm $DIR/rpm_files_generated/refitdb*

# generate empty directories that github would otherwise delete (avoids .gitkeep in directory)
mkdir -p $DIR/refitdb_build/refitdb_rpm/usr/bin
mkdir -p $DIR/refitdb_build/refitdb_rpm/usr/lib64/redis/modules
mkdir -p $DIR/refitdb_build/refitdb_rpm/var/lib/refitdb
mkdir -p $DIR/refitdb_build/refitdb_rpm/var/log/refitdb

# move binaries to bin
rm $DIR/refitdb_build/refitdb_rpm/usr/bin/*
cp $DIR/../../src/refitdb-server $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-sentinel $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-cli $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-benchmark $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-check-aof $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-check-rdb $DIR/refitdb_build/refitdb_rpm/usr/bin/
cp $DIR/../../src/refitdb-diagnostic-tool $DIR/refitdb_build/refitdb_rpm/usr/bin/

# Ship the licenses of RefitDB, of the third-party code embedded in it and of
# the dependencies linked into the binaries, as their licenses require for
# binary distributions (see deps/README.md). Copied from the sources at each
# build so that they cannot get out of date.
LICENSES=$DIR/refitdb_build/refitdb_rpm/usr/share/licenses/refitdb
rm -rf "$LICENSES"
install -D -m 644 $DIR/../../COPYING "$LICENSES/COPYING"
install -D -m 644 $DIR/../../THIRD-PARTY-NOTICES "$LICENSES/THIRD-PARTY-NOTICES"
for f in concurrentqueue/LICENSE.md hdr_histogram/COPYING.txt hdr_histogram/LICENSE.txt \
         hiredis/COPYING jemalloc/COPYING linenoise/LICENSE lua/COPYRIGHT \
         rocksdb/LICENSE.Apache rocksdb/LICENSE.leveldb; do
    install -D -m 644 "$DIR/../../deps/$f" "$LICENSES/deps/$f" || exit 1
done

# update spec file with build info
sed -i '2d' $DIR/refitdb_build/refitdb.spec
sed -i -E "1a\Version     : $version" $DIR/refitdb_build/refitdb.spec
sed -i '3d' $DIR/refitdb_build/refitdb.spec
sed -i -E "2a\Release     : $release%{?dist}" $DIR/refitdb_build/refitdb.spec

mkdir -p /root/rpmbuild/BUILDROOT/refitdb-$version-$release$dist.$arch
cp -r $DIR/refitdb_build/refitdb_rpm/* /root/rpmbuild/BUILDROOT/refitdb-$version-$release$dist.$arch/
rpmbuild -bb $DIR/refitdb_build/refitdb.spec
mv /root/rpmbuild/RPMS/$arch/* $DIR/rpm_files_generated

exit
