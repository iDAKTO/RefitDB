#!/bin/sh
set -e

# first arg is `-f` or `--some-option`
# or first arg is `something.conf`
if [ "${1#-}" != "$1" ] || [ "${1%.conf}" != "$1" ]; then
        set -- refitdb-server "$@"
fi

# if KEYDB_PASSWORD is set, add it to the arguments
if [ -n "$KEYDB_PASSWORD" ]; then
        set -- "$@" --requirepass "${KEYDB_PASSWORD}"
fi

# allow the container to be started with `--user`
if [ "$1" = "refitdb-server" ] && [ "$(id -u)" = "0" ]; then
        find . \! -user keydb -exec chown keydb '{}' +
        exec su-exec keydb "$0" "$@"
fi

exec "$@"
