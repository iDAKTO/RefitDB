##### RefitDB is iDAKTO's fork of KeyDB. Snap Inc. has not maintained KeyDB since March 2024; [iDAKTO](https://www.idakto.com) maintains RefitDB for use in its products. See [Project Support](#project-support) for details.

##### Documentation: the [KeyDB documentation](https://docs.keydb.dev), run by the former maintainers of KeyDB, still applies to RefitDB for the most part, with the new names (see [Names](#names)).


What is RefitDB?
----------------

RefitDB is a fork of KeyDB, a high performance fork of Redis with a focus on multithreading, memory efficiency, and high throughput. Its name comes from the refit of a ship: its overhaul in a shipyard, before it returns to sea.

In addition to performance improvements, RefitDB offers features such as Active Replication, FLASH Storage and Subkey Expires. RefitDB has a MVCC architecture that allows you to execute queries such as KEYS and SCAN without blocking the database and degrading performance.

RefitDB is based on Redis 6.2 and maintains compatibility with the Redis protocol, modules, and scripts.  This includes the atomicity guarantees for scripts and transactions, making RefitDB a drop in replacement for existing Redis 6.2 deployments.

Active-Replication simplifies hot-spare failover allowing you to easily distribute writes over replicas and use simple TCP based load balancing/failover.

The chart below, published by the former maintainers of KeyDB, compares several KeyDB and Redis setups, including the Redis6 io-threads option, and TLS benchmarks.

<img src="https://docs.keydb.dev/img/blog/2020-09-15/ops_comparison.png"/>

See the full benchmark results and setup information here: https://docs.keydb.dev/blog/2020/09/29/blog-post/

Why did KeyDB fork Redis?
-------------------------

The authors of KeyDB explained their fork of Redis as follows:

> KeyDB has a different philosophy on how the codebase should evolve.  We feel that ease of use, high performance, and a "batteries included" approach is the best way to create a good user experience.  While we have great respect for the Redis maintainers it is our opinion that the Redis approach focuses too much on simplicity of the code base at the expense of complexity for the user.  This results in the need for external components and workarounds to solve common problems - resulting in more complexity overall.
>
> Because of this difference of opinion features which are right for KeyDB may not be appropriate for Redis.  A fork allows us to explore this new development path and implement features which may never be a part of Redis.

Project Support
-------------------

KeyDB was created by John Sully and EQ Alpha Technology, and joined Snap Inc. in 2022 (see the [announcement](https://docs.keydb.dev/news/2022/05/12/keydb-joins-snap)). Snap Inc. has not maintained the project since March 2024, the date of the last upstream commit.

iDAKTO forked it under the name RefitDB for use in its products. RefitDB is not affiliated with or endorsed by Snap Inc. or by the authors of KeyDB or Redis; KeyDB and Redis are trademarks of their respective owners. RefitDB remains fully open source under the BSD-3 license, and bug reports and pull requests are welcome.

The community channels listed on [docs.keydb.dev](https://docs.keydb.dev) (Slack, forum, meetup) were run by the former maintainers of KeyDB and are not monitored by iDAKTO. Please report issues and send pull requests on [GitHub](https://github.com/iDAKTO/RefitDB).

About iDAKTO
------------

[iDAKTO](https://www.idakto.com), founded in 2019, makes digital identity easier to create, use and share. Its open platform covers the whole digital identity lifecycle, from onboarding to governance: secure reading of electronic ID documents, biometrics, EUDI wallets and identity verification, built around its iDCluster identity platform. Its solutions are deployed by governments and businesses and provide 200 million users with a digital ID of legal value.

Names
-----

RefitDB renames what KeyDB installed:

| KeyDB                                     | RefitDB                                         |
|-------------------------------------------|-------------------------------------------------|
| `keydb-server`, `keydb-cli`, ... binaries | `refitdb-server`, `refitdb-cli`, ...            |
| `keydb.conf`, `/etc/keydb`                | `refitdb.conf`, `/etc/refitdb`                  |
| `keydb-*` DEB packages, `keydb` RPM       | `refitdb-*` DEB packages, `refitdb` RPM         |
| `keydb` system user, `/var/lib/keydb`...  | `refitdb` system user, `/var/lib/refitdb`...    |
| Docker `KEYDB_PASSWORD`                   | Docker `REFITDB_PASSWORD`                       |

To stay compatible with KeyDB applications, data and nodes, RefitDB keeps the
technical names of KeyDB: the `KEYDB.*` commands, the `keydb` Lua table, the
`INFO keydb` section, the `keydb-fastsync` replication capability, the
`enable-keydb-fastsync` option and the fields KeyDB stores in RDB files and
FLASH databases. The `refitdb.*` commands, the `refitdb` Lua table and
`INFO refitdb` are aliases of the first three.


Additional Resources
--------------------

Learn more using the [KeyDB documentation](https://docs.keydb.dev), run by the former maintainers of KeyDB


Benchmarking RefitDB
------------------

Please note refitdb-benchmark and redis-benchmark are currently single threaded and too slow to properly benchmark RefitDB.  We recommend using a redis cluster benchmark tool such as [memtier](https://github.com/RedisLabs/memtier_benchmark).  Please ensure your machine has enough cores for both RefitDB and memtier if testing locally.  RefitDB expects exclusive use of any cores assigned to it.


New Configuration Options
-------------------------

With new features comes new options. All other configuration options behave as you'd expect.  Your existing configuration files should continue to work unchanged.

```
    server-threads N
    server-thread-affinity [true/false]
```
The number of threads used to serve requests.  This should be related to the number of queues available in your network hardware, *not* the number of cores on your
machine.  Because RefitDB uses spinlocks to reduce latency; making this too high will reduce performance.  We recommend using 4 here.  By default this is set to two.

```
min-clients-per-thread 50
```
The minimum number of clients on a thread before RefitDB assigns new connections to a different thread. Tuning this parameter is a tradeoff between locking overhead and distributing the workload over multiple cores

```
replica-weighting-factor 2
```
RefitDB will attempt to balance clients across threads evenly; However, replica clients are usually much more expensive than a normal client, and so RefitDB will try to assign fewer clients to threads with a replica.  The weighting factor below is intended to help tune this behavior.  A replica weighting factor of 2 means we treat a replica as the equivalent of two normal clients.  Adjusting this value may improve performance when replication is used.  The best weighting is workload specific - e.g. read heavy workloads should set this to 1.  Very write heavy workloads may benefit from higher numbers.

```
active-client-balancing yes
```
Should RefitDB make active attempts at balancing clients across threads?  This can impact performance accepting new clients.  By default this is enabled.  If disabled there is still a best effort from the kernel to distribute across threads with SO_REUSEPORT but it will not be as fair. By default this is enabled

```
    active-replica yes
```
If you are using active-active replication set `active-replica` option to “yes”. This will enable both instances to accept reads and writes while remaining synced. [Click here](https://docs.keydb.dev/docs/active-rep/) to see more on active-rep in our docs section. There are also [docker examples]( https://docs.keydb.dev/docs/docker-active-rep/) on docs.

```
multi-master-no-forward no
```
Avoid forwarding RREPLAY messages to other masters? WARNING: This setting is dangerous! You must be certain all masters are connected to eachother in a true mesh topology or data loss will occur! This command can be used to reduce multimaster bus traffic


```
    db-s3-object /path/to/bucket
```
If you would like RefitDB to dump and load directly to AWS S3 this option specifies the bucket.  Using this option with the traditional RDB options will result in RefitDB backing up twice to both locations.  If both are specified RefitDB will first attempt to load from the local dump file and if that fails load from S3.  This requires the AWS CLI tools to be installed and configured which are used under the hood to transfer the data.


```
storage-provider flash /path/to/flash
```
If you would like to use RefitDB FLASH storage, specify the storage medium followed by the directory path on your local SSD volume. Note that this feature is still considered experimental and should be used with discretion. See [FLASH Documentation](https://docs.keydb.dev/docs/flash) for more details on configuration and setting up your FLASH volume. 


Building RefitDB
--------------

RefitDB can be compiled and is tested for use on Linux.  RefitDB currently relies on SO_REUSEPORT's load balancing behavior which is available only in Linux.  When we support marshalling connections across threads we plan to support other operating systems such as FreeBSD.

More on CentOS/Archlinux/Alpine/Debian/Ubuntu dependencies and builds can be found here: https://docs.keydb.dev/docs/build/

Init and clone submodule dependencies:

    % git submodule init && git submodule update

Install dependencies:

    % sudo apt install build-essential nasm autotools-dev autoconf libjemalloc-dev tcl tcl-dev uuid-dev libbz2-dev libzstd-dev liblz4-dev libsnappy-dev libssl-dev

Compiling is as simple as:

    % make

To build with systemd support, you'll need systemd development libraries (such 
as libsystemd-dev on Debian/Ubuntu or systemd-devel on CentOS) and run:

    % make USE_SYSTEMD=yes

To append a suffix to RefitDB program names, use:

    % make PROG_SUFFIX="-alt"

***Note that the following dependencies may be needed: 
    % sudo apt-get install autoconf autotools-dev libnuma-dev libtool

RefitDB by default is built with TLS enabled. To build without TLS support, use:

    % make BUILD_TLS=no

Running the tests with TLS enabled (you will need `tcl-tls`
installed):

    % ./utils/gen-test-certs.sh
    % ./runtest --tls

To build with RefitDB FLASH support, use:

    % make ENABLE_FLASH=yes

***Note that the RefitDB FLASH feature is considered experimental (beta) and should used with discretion


Fixing build problems with dependencies or cached build options
---------

RefitDB has some dependencies which are included in the `deps` directory.
`make` does not automatically rebuild dependencies even if something in
the source code of dependencies changes.

When you update the source code with `git pull` or when code inside the
dependencies tree is modified in any other way, make sure to use the following
command in order to really clean everything and rebuild from scratch:

    make distclean

This will clean: jemalloc, lua, hiredis, linenoise.

Also if you force certain build options like 32bit target, no C compiler
optimizations (for debugging purposes), and other similar build time options,
those options are cached indefinitely until you issue a `make distclean`
command.

Fixing problems building 32 bit binaries
---------

If after building RefitDB with a 32 bit target you need to rebuild it
with a 64 bit target, or the other way around, you need to perform a
`make distclean` in the root directory of the RefitDB distribution.

In case of build errors when trying to build a 32 bit binary of RefitDB, try
the following steps:

* Install the package libc6-dev-i386 (also try g++-multilib).
* Try using the following command line instead of `make 32bit`:
  `make CFLAGS="-m32 -march=native" LDFLAGS="-m32"`

Allocator
---------

Selecting a non-default memory allocator when building RefitDB is done by setting
the `MALLOC` environment variable. RefitDB is compiled and linked against libc
malloc by default, with the exception of jemalloc being the default on Linux
systems. This default was picked because jemalloc has proven to have fewer
fragmentation problems than libc malloc.

To force compiling against libc malloc, use:

    % make MALLOC=libc

To compile against jemalloc on Mac OS X systems, use:

    % make MALLOC=jemalloc

Monotonic clock
---------------

By default, RefitDB will build using the POSIX clock_gettime function as the
monotonic clock source.  On most modern systems, the internal processor clock
can be used to improve performance.  Cautions can be found here: 
    http://oliveryang.net/2015/09/pitfalls-of-TSC-usage/

To build with support for the processor's internal instruction clock, use:

    % make CFLAGS="-DUSE_PROCESSOR_CLOCK"

Verbose build
-------------

RefitDB will build with a user friendly colorized output by default.
If you want to see a more verbose output, use the following:

    % make V=1

Running RefitDB
-------------

To run RefitDB with the default configuration, just type:

    % cd src
    % ./refitdb-server

If you want to provide your refitdb.conf, you have to run it using an additional
parameter (the path of the configuration file):

    % cd src
    % ./refitdb-server /path/to/refitdb.conf

It is possible to alter the RefitDB configuration by passing parameters directly
as options using the command line. Examples:

    % ./refitdb-server --port 9999 --replicaof 127.0.0.1 6379
    % ./refitdb-server /etc/refitdb/6379.conf --loglevel debug

All the options in refitdb.conf are also supported as options using the command
line, with exactly the same name.


Running RefitDB with TLS:
------------------

Please consult the [TLS.md](TLS.md) file for more information on
how to use RefitDB with TLS.


Playing with RefitDB
------------------

You can use refitdb-cli to play with RefitDB. Start a refitdb-server instance,
then in another terminal try the following:

    % cd src
    % ./refitdb-cli
    refitdb> ping
    PONG
    refitdb> set foo bar
    OK
    refitdb> get foo
    "bar"
    refitdb> incr mycounter
    (integer) 1
    refitdb> incr mycounter
    (integer) 2
    refitdb>

You can find the list of all the available commands at https://docs.keydb.dev/docs/commands/ (KeyDB documentation)

Installing RefitDB
-----------------

In order to install RefitDB binaries into /usr/local/bin, just use:

    % make install

You can use `make PREFIX=/some/other/directory install` if you wish to use a
different destination.

Make install will just install binaries in your system, but will not configure
init scripts and configuration files in the appropriate place. This is not
needed if you just want to play a bit with RefitDB, but if you are installing
it the proper way for a production system, we have a script that does this
for Ubuntu and Debian systems:

    % cd utils
    % ./install_server.sh

_Note_: `install_server.sh` will not work on Mac OSX; it is built for Linux only.

The script will ask you a few questions and will setup everything you need
to run RefitDB properly as a background daemon that will start again on
system reboots.

You'll be able to stop and start RefitDB using the script named
`/etc/init.d/redis_<portnumber>`, for instance `/etc/init.d/redis_6379`.

Multithreading Architecture
---------------------------

RefitDB works by running the normal Redis event loop on multiple threads.  Network IO, and query parsing are done concurrently.  Each connection is assigned a thread on accept().  Access to the core hash table is guarded by spinlock.  Because the hashtable access is extremely fast this lock has low contention.  Transactions hold the lock for the duration of the EXEC command.  Modules work in concert with the GIL which is only acquired when all server threads are paused.  This maintains the atomicity guarantees modules expect.

Unlike most databases the core data structure is the fastest part of the system.  Most of the query time comes from parsing the REPL protocol and copying data to/from the network.


Code contributions
-----------------

Note: by contributing code to the RefitDB project in any form, including sending
a pull request via Github, a code fragment or patch via private email or
public discussion groups, you agree to release your code under the terms
of the BSD license that you can find in the COPYING file included in the RefitDB
source distribution.

Please see the CONTRIBUTING file in this source distribution for more
information.


