🚢 RefitDB
==========

RefitDB is a multithreaded in-memory key-value database. It is a fork of
[KeyDB](https://github.com/Snapchat/KeyDB), maintained by
[iDAKTO](https://www.idakto.com) for use in its products. RefitDB includes code
that is based on a fork of Redis® Open Source version 6.2.

Its name comes from the refit of a ship: its overhaul in a shipyard before it
returns to sea.


History
-------

- KeyDB was created by John Sully and developed by EQ Alpha Technology, which
  Snap Inc. acquired in 2022.
- The last change to the source code of KeyDB dates from April 2024.
- iDAKTO forked KeyDB under the name RefitDB to maintain its own version for
  its products: security and bug fixes, builds with current compilers, packages
  and Docker images.

RefitDB does not follow the KeyDB repository. Fixes from other projects are
ported only when their license allows it (see [License](#license)).


Features
--------

RefitDB keeps the features of KeyDB:

- multithreaded network I/O and query parsing (`server-threads`);
- active replication, where two replicas accept writes and replicate to each
  other (`active-replica yes`), and multi-master setups;
- FLASH storage on top of RocksDB (`storage-provider flash`, experimental);
- expiration of single members of sets, hashes and sorted sets
  (`EXPIREMEMBER`);
- `KEYS` and `SCAN` that do not block the server, thanks to MVCC snapshots;
- TLS, built in by default.

It speaks the RESP protocol and supports modules and Lua scripts.


Quick start with Docker
-----------------------

Start a server with a password, reachable from the local machine only, that
keeps its data in the `refitdb-data` volume:

    % docker run -d --name refitdb -p 127.0.0.1:6379:6379 \
          -e REFITDB_PASSWORD=change-me -v refitdb-data:/data \
          ghcr.io/idakto/refitdb:main

Connect with the command line client of the image, which asks for the password:

    % docker exec -it refitdb refitdb-cli --askpass
    Please input password: *********
    127.0.0.1:6379> set foo bar
    OK
    127.0.0.1:6379> get foo
    "bar"

Without `REFITDB_PASSWORD`, the server accepts every client that can reach it:
the images turn protected mode off.

Stop the server and remove its container; the volume keeps the data:

    % docker stop refitdb && docker rm refitdb

To change the options, start a new container with them after the default command:

    % docker run -d --name refitdb -p 127.0.0.1:6379:6379 \
          -e REFITDB_PASSWORD=change-me -v refitdb-data:/data \
          ghcr.io/idakto/refitdb:main \
          refitdb-server /etc/refitdb/refitdb.conf --server-threads 4

There are three images:

| Tag                      | Content                                                           |
|--------------------------|-------------------------------------------------------------------|
| `main`                   | Alpine Linux, with a shell and `REFITDB_PASSWORD`                 |
| `main-distroless`        | RefitDB only: no shell, no `REFITDB_PASSWORD`, no modules         |
| `main-distroless-compat` | `main-distroless` with a minimal shell, for Kubernetes init containers |

[pkg/docker/README.md](pkg/docker/README.md) describes them, the tags of the
other branches and commits, and how to build the images.


Names and compatibility with KeyDB
----------------------------------

RefitDB renames what KeyDB installed:

| KeyDB                                       | RefitDB                                         |
|---------------------------------------------|-------------------------------------------------|
| `keydb-server`, `keydb-cli`, ... binaries   | `refitdb-server`, `refitdb-cli`, ...            |
| `keydb.conf`, `/etc/keydb`                  | `refitdb.conf`, `/etc/refitdb`                  |
| `keydb-*` DEB packages, `keydb` RPM package | `refitdb-*` DEB packages, `refitdb` RPM package |
| `keydb` system user, `/var/lib/keydb`, ...  | `refitdb` system user, `/var/lib/refitdb`, ...  |
| `KEYDB_PASSWORD` (Docker image)             | `REFITDB_PASSWORD`                              |
| `keydb_modstatsd` module                    | `refitdb_modstatsd` module                      |

To stay compatible with KeyDB applications, data files and nodes, RefitDB keeps
the technical names of KeyDB: the `KEYDB.*` commands, the `keydb` Lua table, the
`INFO keydb` section, the `keydb-fastsync` replication capability and its
`enable-keydb-fastsync` option, and the fields KeyDB stores in RDB files and
FLASH databases. The `refitdb.*` commands, the `refitdb` Lua table and
`INFO refitdb` are aliases of the first three.

RefitDB announces to clients the Redis version it is compatible with, 6.2.6
(`redis_version` in `INFO`, `version` in `HELLO`), because client libraries use it to
choose the commands they send. The version of RefitDB is `refitdb_version` in `INFO`.
The `version-override` option changes the first one only.

Upgrading from the KeyDB packages is not automatic: install the RefitDB
packages, then move the configuration and the data to the new paths.


Building
--------

RefitDB builds and runs on Linux only: it relies on the load balancing of
`SO_REUSEPORT`.

Install the build dependencies (Debian and Ubuntu; the CI workflow in
`.github/workflows/tests.yml` has the exact list):

    % sudo apt-get install build-essential pkg-config libssl-dev uuid-dev \
          libbz2-dev zlib1g-dev libsnappy-dev liblz4-dev libzstd-dev \
          tcl tcl-tls

Then build:

    % make -j$(nproc)

Build options:

| Option                              | Effect                                                  |
|-------------------------------------|---------------------------------------------------------|
| `BUILD_TLS=no`                      | build without TLS (TLS is built in by default)          |
| `ENABLE_FLASH=yes`                  | build FLASH storage (run `git submodule update --init deps/rocksdb` first) |
| `USE_SYSTEMD=yes`                   | systemd notifications (needs `libsystemd-dev`)          |
| `MALLOC=libc`                       | use the libc allocator instead of jemalloc              |
| `PROG_SUFFIX=-alt`                  | append a suffix to the program names                    |
| `REFITDB_CFLAGS`, `REFITDB_LDFLAGS` | extra compiler and linker flags for RefitDB itself      |
| `V=1`                               | verbose build output                                    |

Build options and the dependencies in `deps/` are cached: after changing
options or updating the sources, run `make distclean` before building again.


Running
-------

    % ./src/refitdb-server                          # default configuration
    % ./src/refitdb-server /path/to/refitdb.conf    # with a configuration file
    % ./src/refitdb-server --port 9999 --server-threads 4

Every option of [refitdb.conf](refitdb.conf), which documents them all, can also
be given on the command line. [TLS.md](TLS.md) explains how to set up TLS.

Connect with the command line client:

    % ./src/refitdb-cli
    127.0.0.1:6379> set foo bar
    OK
    127.0.0.1:6379> get foo
    "bar"

The main options that RefitDB inherits from KeyDB:

- `server-threads N`: the number of threads that serve clients (1 by default,
  2 in `refitdb.conf`). Match it to the number of queues of the network card
  rather than to the number of cores; 4 is a good start.
- `server-thread-affinity yes`: pin the server threads to cores.
- `min-clients-per-thread`, `replica-weighting-factor`, `active-client-balancing`:
  how clients are spread over the threads.
- `active-replica yes`: accept writes on a replica, for active replication.
- `multi-master yes`: replicate from several masters at once.
- `storage-provider flash /path/to/dir`: keep the data set in RocksDB on an SSD
  (experimental).
- `db-s3-object s3://bucket/dump.rdb`: also save and load the RDB file on AWS
  S3, through the AWS CLI.

`refitdb-benchmark` is single-threaded and cannot load a multithreaded server
fully: use a multithreaded tool such as
[memtier_benchmark](https://github.com/RedisLabs/memtier_benchmark) instead.


Installing
----------

    % make install                    # installs the binaries in /usr/local/bin
    % make PREFIX=/some/dir install

`utils/install_server.sh` sets up a configuration file and an init script for a
production server. Packages and images can be built from the sources:

- DEB packages: [pkg/deb/README.md](pkg/deb/README.md);
- RPM package: [pkg/rpm/README.md](pkg/rpm/README.md);
- Docker images: [pkg/docker/README.md](pkg/docker/README.md).


Testing
-------

    % ./runtest                                 # main test suite
    % ./runtest --config server-threads 3       # in multithreaded mode
    % ./runtest-cluster                         # cluster tests
    % ./runtest-sentinel                        # sentinel tests
    % ./runtest-moduleapi                       # module API tests

To run the tests with TLS, generate the test certificates first:

    % ./utils/gen-test-certs.sh
    % ./runtest --tls


License
-------

RefitDB is free software under the BSD 3-Clause license. The license and the
copyright notices of the authors of the code RefitDB derives from are in
[COPYING](COPYING). RefitDB keeps them all, and its own code is released
under the same license.

As the license requires:

- redistributions of the source code keep the copyright notices, the list of
  conditions and the disclaimer of `COPYING`;
- binary redistributions reproduce them in their documentation: the DEB and RPM
  packages and the Docker images ship `COPYING`, `THIRD-PARTY-NOTICES` and the
  licenses of the dependencies;
- the names of the copyright holders and contributors are not used to endorse
  or promote RefitDB without their prior written permission.

RefitDB also includes third-party code under other licenses:

- [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES) reproduces the notices of the code
  embedded in `src/` and of the Lua libraries;
- [deps/README.md](deps/README.md) lists the license of each dependency in
  `deps/` and the binaries that use it.

The software is provided "as is", without warranty of any kind: see `COPYING`.

By contributing to RefitDB (pull request, patch or any other form), you agree to
release your contribution under the BSD 3-Clause license.


Trademarks
----------

Redis is a registered trademark of Redis Ltd. Any rights therein are reserved
to Redis Ltd.

RefitDB is not affiliated with, endorsed, supported or certified by Redis Ltd.,
Snap Inc. or the authors of KeyDB.


Support and contributions
-------------------------

Report bugs and send pull requests on
[GitHub](https://github.com/iDAKTO/RefitDB). The community channels of KeyDB
(Slack, forum) were run by its former maintainers and are not monitored by
iDAKTO.

Contributors are expected to follow the code of conduct in [CONDUCT](CONDUCT).


About iDAKTO
------------

iDAKTO, founded in 2019, makes digital identity easier to create, use and
share, with a platform that covers the whole digital identity lifecycle. See
[www.idakto.com](https://www.idakto.com) for more information.
