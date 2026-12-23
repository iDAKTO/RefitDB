#!/bin/sh
# Print the version of the DEB and RPM packages, taken from src/version.h.
#
# A pre-release such as 7.0.0-beta.1 becomes 7.0.0~beta.1: RPM does not allow
# "-" in a version, and both dpkg and RPM sort "~" before anything else, so
# that 7.0.0 is an upgrade of 7.0.0~beta.1.
set -eu

version=$(sed -n 's/^#define REFITDB_REAL_VERSION "\(.*\)"$/\1/p' \
    "$(dirname "$0")/../src/version.h")
[ -n "$version" ] || { echo "no REFITDB_REAL_VERSION in src/version.h" >&2; exit 1; }
echo "$version" | sed 's/-/~/'
