#!/bin/sh
# Smoke test for the RefitDB DEB or RPM packages: installs every package of
# <package-dir> on the system this script runs on, as root (a fresh container
# of the distribution the packages were built for), then checks that the
# programs run, that the server answers and can use the FLASH storage
# provider, that the license files are installed and that the packages can be
# removed. The container has no running systemd, as some servers do not.
#
# Usage: pkg/test-packages.sh <package-dir>
set -eu

DIR=$(cd "${1:?usage: $0 <package-dir>}" && pwd)
FAILED=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; FAILED=1; }

if command -v apt-get > /dev/null; then
    export DEBIAN_FRONTEND=noninteractive
    # The Ubuntu images tell dpkg not to install /usr/share/doc, where the
    # license files are.
    rm -f /etc/dpkg/dpkg.cfg.d/excludes
    apt-get update
    apt-get install -y "$DIR"/*.deb
    licenses=/usr/share/doc/refitdb-tools/licenses
elif command -v dnf > /dev/null; then
    dnf install -y "$DIR"/*.rpm
    licenses=/usr/share/licenses/refitdb
else
    echo "no apt-get or dnf on this system" >&2
    exit 1
fi

# refitdb-check-aof and refitdb-check-rdb have no --version: they are run on
# the files of the server below.
for p in refitdb-server refitdb-cli refitdb-benchmark refitdb-sentinel; do
    if "$p" --version > /dev/null 2>&1 || "$p" -v > /dev/null 2>&1; then
        pass "$p runs"
    else
        fail "$p runs"
    fi
done

# The "-" of a pre-release (7.0.0-beta.1) is "~" in the packages, see
# pkg/version.sh.
if command -v dpkg-query > /dev/null; then
    packaged=$(dpkg-query -W -f '${source:Upstream-Version}' refitdb-server)
else
    packaged=$(rpm -q --qf '%{VERSION}' refitdb)
fi
version=$(refitdb-server --version | sed -n 's/.* v=\([^ ]*\) .*/\1/p')
if [ -n "$version" ] && [ "$packaged" = "$(echo "$version" | sed 's/-/~/')" ]; then
    pass "the version of the package is the one of the server ($packaged)"
else
    fail "the version of the package ($packaged) is the one of the server ($version)"
fi

data=$(mktemp -d)
refitdb-server --port 6399 --dir "$data" --daemonize yes \
    --logfile "$data/refitdb.log" --storage-provider flash "$data/flash"
i=0
until [ "$(refitdb-cli -p 6399 ping 2>/dev/null)" = PONG ]; do
    i=$((i + 1))
    if [ $i -ge 50 ]; then
        cat "$data/refitdb.log"
        break
    fi
    sleep 0.2
done
if [ "$(refitdb-cli -p 6399 set key value)" = OK ] &&
   [ "$(refitdb-cli -p 6399 get key)" = value ]; then
    pass "the server answers, with the FLASH storage provider"
else
    fail "the server answers, with the FLASH storage provider"
fi
refitdb-cli -p 6399 save > /dev/null 2>&1 || true
refitdb-cli -p 6399 shutdown nosave > /dev/null 2>&1 || true

if refitdb-check-rdb "$data/dump.rdb" > /dev/null 2>&1; then
    pass "refitdb-check-rdb runs"
else
    fail "refitdb-check-rdb runs"
fi
printf '*1\r\n$4\r\nPING\r\n' > "$data/ping.aof"
if refitdb-check-aof "$data/ping.aof" > /dev/null 2>&1; then
    pass "refitdb-check-aof runs"
else
    fail "refitdb-check-aof runs"
fi

for f in COPYING THIRD-PARTY-NOTICES deps/hiredis/COPYING deps/jemalloc/COPYING \
         deps/rocksdb/LICENSE.Apache; do
    if [ -f "$licenses/$f" ]; then
        pass "$licenses/$f is installed"
    else
        fail "$licenses/$f is installed"
    fi
done

if command -v apt-get > /dev/null; then
    remove="apt-get purge -y refitdb refitdb-server refitdb-sentinel refitdb-tools"
else
    remove="dnf remove -y refitdb"
fi
if $remove; then
    pass "the packages can be removed"
else
    fail "the packages can be removed"
fi

exit $FAILED
