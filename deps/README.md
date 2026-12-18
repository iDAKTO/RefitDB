This directory contains all RefitDB dependencies, except for the libc that
should be provided by the operating system.

* **Jemalloc** is our memory allocator, used as replacement for libc malloc on Linux by default. It has good performances and excellent fragmentation behavior. This component is upgraded from time to time.
* **hiredis** is the official C client library for Redis. It is used by refitdb-cli, refitdb-benchmark and RefitDB Sentinel. It is developed externally, so we just upgrade it as needed.
* **linenoise** is a readline replacement. It is developed by the same authors of Redis but is managed as a separated project and updated as needed.
* **lua** is Lua 5.1 with minor changes for security and additional libraries.

Licenses
===

Every dependency keeps its own license, in its directory. All of them are
compatible with the BSD-3-Clause license of RefitDB. Binary distributions (the
Docker images in `pkg/docker`, the DEB and RPM packages in `pkg/deb` and
`pkg/rpm`) must ship the license of each dependency linked into the binaries,
next to the RefitDB `COPYING` file and to `THIRD-PARTY-NOTICES`, which reproduces
the notices of the third-party code embedded in `src/` and `deps/lua/src`.

| Dependency        | License                                      | License files                          | Used by |
|-------------------|----------------------------------------------|----------------------------------------|---------|
| concurrentqueue   | Simplified BSD or Boost 1.0 (semaphore: zlib) | `concurrentqueue/LICENSE.md`           | refitdb-server (headers only) |
| cpp-statsd-client | MIT                                          | `cpp-statsd-client/LICENSE.md`         | the `refitdb_modstatsd` module, not shipped |
| hdr_histogram     | CC0 1.0 or BSD-2-Clause                      | `hdr_histogram/LICENSE.txt`, `hdr_histogram/COPYING.txt` | refitdb-benchmark |
| hiredis           | BSD-3-Clause                                 | `hiredis/COPYING`                      | all binaries |
| jemalloc          | BSD-2-Clause                                 | `jemalloc/COPYING`                     | all binaries |
| linenoise         | BSD-2-Clause                                 | `linenoise/LICENSE`                    | refitdb-cli |
| lua               | MIT (bundled cjson, cmsgpack, struct and bit libraries: MIT, notices in their sources) | `lua/COPYRIGHT` | refitdb-server |
| memkind           | BSD-3-Clause (some files: BSD-2-Clause, an Intel ACPI BSD-style license, or Apache-2.0 for `include/memkind/internal/tbb_mem_pool_policy.h`; bundled jemalloc: BSD-2-Clause) | `memkind/src/COPYING`, `memkind/src/copying_headers/`, `memkind/src/jemalloc/COPYING` | refitdb-server with `MALLOC=memkind`, not used by the packages and images |
| rocksdb           | Apache-2.0 or GPLv2 (RefitDB uses it under Apache-2.0), plus BSD-3-Clause for code from LevelDB | `rocksdb/LICENSE.Apache`, `rocksdb/LICENSE.leveldb` | refitdb-server with `ENABLE_FLASH=yes` |

Before adding or upgrading a dependency, check that its license is still
compatible with BSD-3-Clause and update this table.

How to upgrade the above dependencies
===

Jemalloc
---

Jemalloc is modified with changes that allow us to implement the
active defragmentation logic. However this feature is not mandatory
and RefitDB is able to understand if the Jemalloc version it is compiled
against supports such modifications. So in theory, if you
are not interested in the active defragmentation, you can replace Jemalloc
just following these steps:

1. Remove the jemalloc directory.
2. Substitute it with the new jemalloc source tree.
3. Edit the Makefile located in the same directory as the README you are
   reading, and change the --with-version in the Jemalloc configure script
   options with the version you are using. This is required because otherwise
   Jemalloc configuration script is broken and will not work nested in another
   git repository.

However note that we change Jemalloc settings via the `configure` script of Jemalloc using the `--with-lg-quantum` option, setting it to the value of 3 instead of 4. This provides us with more size classes that better suit the RefitDB data structures, in order to gain memory efficiency.

If you want to upgrade Jemalloc while also providing support for
active defragmentation, in addition to the above steps you need to perform
the following additional steps:

5. In Jemalloc tree, file `include/jemalloc/jemalloc_macros.h.in`, make sure
   to add `#define JEMALLOC_FRAG_HINT`.
6. Implement the function `je_get_defrag_hint()` inside `src/jemalloc.c`. You
   can see how it is implemented in the current Jemalloc source tree shipped
   with RefitDB, and rewrite it according to the new Jemalloc internals, if they
   changed, otherwise you could just copy the old implementation if you are
   upgrading just to a similar version of Jemalloc.

Hiredis
---

Hiredis uses the SDS string library, that must be the same version used inside RefitDB itself. Hiredis is also very critical for Sentinel. Historically the server often used forked versions of hiredis in a way or the other. In order to upgrade it is advised to take a lot of care:

1. Check with diff if hiredis API changed and what impact it could have in RefitDB.
2. Make sure that the SDS library inside Hiredis and inside RefitDB are compatible.
3. After the upgrade, run the Sentinel tests (`./runtest-sentinel`).
4. Check manually that refitdb-cli and refitdb-benchmark behave as expected, since we have no tests for CLI utilities currently.

Linenoise
---

Linenoise is rarely upgraded as needed. The upgrade process is trivial since
RefitDB uses a non modified version of linenoise, so to upgrade just do the
following:

1. Remove the linenoise directory.
2. Substitute it with the new linenoise source tree.

Lua
---

We use Lua 5.1 and no upgrade is planned currently, since we don't want to break
Lua scripts for new Lua features: in the context of RefitDB Lua scripts the
capabilities of 5.1 are usually more than enough, the release is rock solid,
and we definitely don't want to break old scripts.

So upgrading of Lua is up to the RefitDB maintainers and should be a
manual procedure performed by taking a diff between the different versions.

Currently we have at least the following differences between official Lua 5.1
and our version:

1. Makefile is modified to allow a different compiler than GCC.
2. We have the implementation source code, and directly link to the following external libraries: `lua_cjson.o`, `lua_struct.o`, `lua_cmsgpack.o` and `lua_bit.o`.
3. There is a security fix in `ldo.c`, line 498: The check for `LUA_SIGNATURE[0]` is removed in order to avoid direct bytecode execution.


