#!/bin/sh
set -e

# first arg is `-f` or `--some-option`
# or first arg is `something.conf`
if [ "${1#-}" != "$1" ] || [ "${1%.conf}" != "$1" ]; then
        set -- refitdb-server "$@"
fi

# if REFITDB_PASSWORD is set, add it to the arguments
if [ -n "$REFITDB_PASSWORD" ]; then
        set -- "$@" --requirepass "${REFITDB_PASSWORD}"
fi

# allow the container to be started with `--user`
if [ "$1" = "refitdb-server" ] && [ "$(id -u)" = "0" ]; then
        find . \! -user refitdb -exec chown refitdb '{}' +
        exec su-exec refitdb "$0" "$@"
fi

exec "$@"
