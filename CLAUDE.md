# CLAUDE.md

Guidance for Claude Code when working in this repository.

RefitDB is a high-performance, multithreaded fork of KeyDB, written mostly in C and C++
(`src/`), with a Tcl-based test suite (`tests/`). It is an open-source project hosted on
GitHub: every change should be easy to review, well tested, and consistent with existing code.

RefitDB is iDAKTO's fork of KeyDB (`github.com/iDAKTO/RefitDB`). KeyDB is based on
Redis 6.2.6; Snap Inc. owns it, and its code has not changed since April 2024, and
iDAKTO forked it under the name RefitDB for use in its products (see "History"
in `README.md`). There is no upstream to sync with anymore: fixes are written here or ported
from other projects under the rules of [Licensing and provenance](#licensing-and-provenance).

Naming: the product, binaries (`refitdb-server`, `refitdb-cli`, ...), configuration
file (`refitdb.conf`), packages, paths and Docker images are named RefitDB / refitdb.
The technical identifiers that KeyDB clients, data and nodes depend on keep their
KeyDB names on purpose: the `KEYDB.*` commands, the `keydb` Lua table, the `INFO keydb`
section and its `# KeyDB` header, the `keydb-fastsync` capability and
`enable-keydb-fastsync` option, the `keydb-subexpire-*` RDB fields, the TLS session id
context, the RocksDB `__keydb__*` keys and `KEYDB_METADATA_ID`. `refitdb.*` commands,
the `refitdb` Lua table and `INFO refitdb` are aliases. Do not rename these
identifiers, and do not add `keydb-*` binary or package aliases. Also kept: the
"KeyDB Specific" comments that mark what KeyDB added to Redis, and the changelogs
of the Debian packages.

Names inherited from Redis also stay where they are not the product's name: code
identifiers (`redisCommand`, `REDIS_*`, the `RedisModule_*` module API), source file
names (`src/redis-cli.c`, ...), the Lua script errors ("Unknown Redis command called
from Lua script", ...) that scripts may match, "since Redis X" mentions,
`utils/redis-copy.rb`, `utils/redis-sha1.rb` and the RPM modules directory
`/usr/lib64/redis/modules`. Messages, logs and help texts written for users name
RefitDB.

## Hard rules

These rules are mandatory and override any default behavior.

1. **English only.** Everything you produce must be in English: code, identifiers,
   comments, commit messages, documentation, test names, log and error messages.
   This applies even when the user talks to you in another language.
2. **Commit locally, never push.** You may create local commits. You must **never** run
   `git push` (in any form, to any remote), force-update remote refs, open pull requests,
   or otherwise publish changes. The maintainer pushes manually.
   **`dev` holds the pending commits**, those not yet accepted into `main`: commit
   there by default, or on a topic branch created from `dev` when the user asks for one.
   The maintainers bring commits from `dev` into `main` once they accept them. Commit on
   `main` only for the CI, release, documentation or bug fixes that the user explicitly
   asks to have there, then rebase `dev` when they ask. Never reset or rewrite `main`.
   **`release/x.y` only receives its version commits and backports** of fixes that are
   already on `main`, once the user has agreed: see [Releases](#releases).
3. **One logical change per commit.** Keep commits atomic and focused: a fix, a feature,
   a refactor, a test addition or a documentation change each go in their own commit.
   Never mix unrelated changes. Never mix pure formatting or refactoring with behavior
   changes. Each commit must build and pass its relevant tests on its own.
4. **Conventional Commits.** Every commit message follows the
   [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) spec (see
   below).
5. **Every fix and every feature comes with tests.** A bug fix must include at least one
   regression test that fails without the fix and passes with it. A feature must include
   tests that cover its nominal behavior and its relevant edge and error cases. Tests go
   in the same commit as the code they cover, unless the user explicitly asks otherwise.

## Commit messages

Format:

```
<type>(<optional scope>): <short summary>

<optional body: what and why, wrapped at 72 columns>

<optional footer(s): BREAKING CHANGE: ..., Fixes #123, Refs #456>
```

Allowed types:

| Type       | Use for                                                    |
|------------|------------------------------------------------------------|
| `feat`     | A new user-facing feature or command/option                |
| `fix`      | A bug fix                                                  |
| `perf`     | A change that improves performance without changing behavior |
| `refactor` | A code change that neither fixes a bug nor adds a feature  |
| `test`     | Adding or fixing tests only                                |
| `docs`     | Documentation only                                         |
| `build`    | Build system, Makefiles, dependencies under `deps/`        |
| `ci`       | CI configuration (`.github/workflows/`)                    |
| `style`    | Formatting, whitespace, no code meaning change             |
| `chore`    | Maintenance that fits nothing above                        |
| `revert`   | Reverting a previous commit                                |

Guidelines:

- Summary in the imperative mood ("add", not "added"/"adds"), lowercase after the
  prefix, no trailing period, at most ~72 characters.
- Use a scope when it helps, usually the subsystem or file area:
  `fix(replication): ...`, `feat(flash): ...`, `build(rocksdb): ...`, `test(expire): ...`.
- The body explains **why** the change is needed and any non-obvious design choice; the
  diff already shows what changed.
- Breaking changes: add `!` after the type/scope and a `BREAKING CHANGE:` footer.
- Reference issues in the footer (`Fixes #123`) when applicable.
- Name the server RefitDB in the message ("RefitDB has no SPUBLISH"). Name KeyDB only
  for facts about its past (KeyDB Pro, the KeyDB 6.2 base a port was adapted from) and
  in kept identifiers (`keydb-fastsync`).

Example:

```
fix(expire): avoid double free when a key expires during MULTI

When a key with a subkey expiration was deleted inside a transaction,
the expire entry was released twice. Release it only once, in the
deletion path.

Adds a regression test in tests/unit/expire.tcl.

Co-Authored-By: <Prompter Name> <prompter@example.com>
```

Authorship:

- Commits are authored by Claude, with the person who prompted the change as co-author.
  Use `Claude <noreply@anthropic.com>` as author and committer (set it with
  `git config user.name "Claude"` and `git config user.email "noreply@anthropic.com"` in
  this repository if it is not already configured).
- End every commit message with a co-author trailer for the person prompting you in the
  current session, and do not add a `Co-Authored-By` line for Claude:

  ```
  Co-Authored-By: <Prompter Name> <prompter@example.com>
  ```

- Take the prompter's identity from the session context (the account of the user running
  Claude Code). If the name or email is not known for sure, ask the user before
  committing; never guess it and never reuse the identity of a previous prompter.
- When several people prompted parts of the same change, add one trailer per person.

Before committing:

- Review `git diff --staged` and stage only the files that belong to that change
  (prefer `git add <path>` or `git add -p` over `git add -A`).
- Never commit build artifacts (`*.o`, `*.d`, binaries in `src/`), generated files,
  temporary files, local configs or secrets.
- Do not amend or rewrite commits you did not create in this session, and do not rewrite
  history that may already be shared, unless the user asks.

## Build

```sh
make -j$(nproc)                                   # default build
make BUILD_TLS=yes -j$(nproc)                     # with TLS (needed for TLS tests)
make REFITDB_CFLAGS='-Werror' REFITDB_CXXFLAGS='-Werror' -j$(nproc)   # as in CI
make distclean                                    # full clean, including deps
```

AddressSanitizer build, to confirm a memory bug (the Makefile has no `SANITIZER`
option; build in a separate worktree to keep the normal build, and run the tests with
`ASAN_OPTIONS=detect_leaks=0`; reports land in the servers' `stderr` under
`tests/tmp/`):

```sh
make MALLOC=libc OPTIMIZATION=-O1 -j$(nproc) \
    REFITDB_CFLAGS='-fsanitize=address -fno-omit-frame-pointer -g' \
    REFITDB_CXXFLAGS='-fsanitize=address -fno-omit-frame-pointer -g' \
    REFITDB_LDFLAGS='-fsanitize=address'
```

FLASH builds (`ENABLE_FLASH=yes`): RocksDB 7.9.2 needs `-include cstdint` with GCC 13+,
passed through its `EXTRA_CXXFLAGS` in `deps/Makefile`. Do not remove it.

After a header is removed or renamed, an incremental build fails with "No rule to
make target '<header>.h'": the dependency files (`src/*.d`) of the previous build
still list it. Run `make distclean` once.

CI builds with `-Werror`: new code must compile without warnings. Build
dependencies on Debian/Ubuntu are listed in the CI workflows
(`.github/workflows/`):

- `tests.yml`: the libc malloc and FLASH builds, and the test suites (main
  suite with TLS and 3 threads, cluster, sentinel, module API, TLS rotation),
  each in its own job; the server logs are kept as artifacts on failure.
- `packages.yml`: the DEB packages (`pkg/deb/build-binary-packages.sh`, in
  Debian and Ubuntu containers), the RPM package (`pkg/rpm/build-packages.sh`,
  Rocky Linux 9), both checked by `pkg/test-packages.sh`, and the three Docker
  images, checked by `test-image.sh` and scanned by Trivy. The packages are
  kept as workflow artifacts; the images that pass are pushed to the GitHub
  container registry (`ghcr.io/<owner>/refitdb`, tags listed in
  `pkg/docker/README.md`). A `v*` tag also gets a draft GitHub release.
- `cve.yml`: osv-scanner looks up the dependencies of `deps/` in the OSV
  database, daily and on every change.

## Tests

```sh
./runtest                                   # main test suite (tests/unit, tests/integration)
./runtest --single unit/expire              # run a single test file
./runtest --single unit/expire --only "<test name>"   # run a single test
./runtest --config server-threads 3         # multithreaded mode, as in CI
./runtest-cluster                           # cluster tests  (tests/cluster)
./runtest-sentinel                          # sentinel tests (tests/sentinel)
./runtest-moduleapi                         # module API tests (tests/modules, tests/unit/moduleapi)
./runtest-rotation                          # TLS certificate rotation tests
```

TLS tests need `./utils/gen-test-certs.sh` first, a `BUILD_TLS=yes` build, and `tcl-tls`.
The test certificates use the `refitdb.test` domain, which the allowlists of
`unit/tls-name-validation` and `unit/tls-auditlog` match, wildcards (`client*.test`)
included: change them together. With a wrong domain, the allowlist tests fail with
"Can't start the Redis server", and the audit log tests pass without checking anything.

Run the tests from a checkout with a short path. The test servers create Unix sockets
under `tests/tmp/`, and a socket path is limited to about 108 bytes. Never run the
suites from a copy in a session scratchpad or another deeply nested directory: use a
short one such as `~/rt`. A path too long shows up as "Can't start the Redis server",
with "Opening Unix socket: bind: Address already in use" in the server log.

`--only` takes the exact test name, not a pattern: `--only "*cmsgpack*"` silently skips
every test. The test name is used as the glob pattern (`lsearch` in
`tests/support/test.tcl`), so a name containing `[`, `*` or `?` may not match either.

Where to put tests:

- Command and data-type behavior: `tests/unit/` (data types in `tests/unit/type/`).
- Replication, persistence, AOF/RDB, multimaster: `tests/integration/`.
- Cluster / sentinel / modules: `tests/cluster/`, `tests/sentinel/`, `tests/modules/` +
  `tests/unit/moduleapi/`.
- Low-level data structures (sds, dict, ziplist, ...): C tests compiled with
  `REDIS_TEST` (see the `redisTests[]` table in `src/server.cpp`).
- A new test file must be registered in `::all_tests` in `tests/test_helper.tcl`.

Testing practice:

- Write the regression test first for a bug fix and confirm it fails before applying the
  fix.
- Run at least the test files touching the modified area before committing; run the full
  `./runtest` for changes with a wide impact (networking, threading, persistence,
  replication).
- Keep tests deterministic: avoid fixed `after` sleeps when `wait_for_condition` can be
  used, and clean up any state you create.
- Stop and resume a server with `pause_process` / `resume_process`
  (`tests/support/util.tcl`), never a bare `exec kill -SIGSTOP`: SIGSTOP is
  asynchronous, and a multithreaded server can keep running for a moment after it.
- To reproduce a failure seen only in the full suite, rerun its file in a loop with
  every CPU busy (for example `nproc * 2` shell busy loops in the background): the
  WAIT races fixed with `pause_process` only showed up that way.
- Consider both single-threaded and `--config server-threads N` behavior: RefitDB is
  multithreaded and many bugs only show up under concurrency.
- Report test results honestly. If a test fails, is flaky or could not be run (missing
  dependency, environment limit), say so explicitly; never claim a change is tested
  without running the tests.
- When a test hangs, dump the threads of the stuck server before the suite gives
  up and kills it: `sudo gdb -p <pid> -batch -ex 'thread apply all bt'`. The
  server's port is in its config file under `tests/tmp/`, and the last
  `### Starting test` line of its `stdout` names the test.
- Cluster and sentinel suites: any text that an instance writes to `stderr` counts as a
  failed test, even when every test prints `OK`: look for it in the `err.txt` of the
  instances. A `perror()` message there is often a server bug, not a test problem.
  `--dont-clean` keeps the logs in `tests/cluster/tmp` and `tests/sentinel/tmp` (the CI
  uses it).
- To reproduce a random cluster or sentinel failure, run copies of the suite in
  parallel, each with its own `redis_base_port` and `sentinel_base_port`
  (`tests/instances.tcl`), bus ports (port + 10000) included. Too many copies fail on
  their own ("Cluster failed to join into a full mesh"): on 20 CPUs, 4 cluster copies
  of 10 nodes work, 8 of 20 nodes do not.
- Do not compare test counts between two full suite runs: `integration/psync2`
  draws its replication scenarios at random, so its number of tests varies
  from one run to the next.
- Sentinel with hostnames: `tests/sentinel/tests/12-hostname-ip-change.tcl` changes
  what a hostname resolves to by running the instances with a private `/etc/hosts`
  (`unshare --user --mount` and `mount --bind`, through `::exec_prefix` in
  `tests/instances.tcl`). It is skipped, with a message, where unprivileged user
  namespaces or the `mount` command are missing (for example Ubuntu 24.04 runners
  with AppArmor's `apparmor_restrict_unprivileged_userns`): check that it ran.
  Before running the Sentinel tests, make sure `mount` is there (`command -v mount`):
  a minimal sandbox may not ship it (on Debian, `sudo apt-get install -y mount`).

## Code style and conventions

- Follow the style of the surrounding code (Redis/KeyDB style: 4-space indentation,
  K&R braces, `camelCase` function names, existing naming prefixes). Do not reformat code
  you are not otherwise changing.
- C++ is allowed in `.cpp` files; keep C files C-compatible.
- Be careful with locking and thread safety: respect the existing lock model
  (`fastlock`, the global lock, per-thread event loops) and document any new locking
  assumption in a comment.
- Use the project's allocation wrappers (`zmalloc`, `zfree`, ...) and `sds` strings, not
  raw `malloc`/`std::string`, in code paths where the existing code does.
- Comments explain *why*, not *what*. Keep them short and in English.
- Keep public behavior compatible with Redis where RefitDB claims compatibility; any
  deliberate divergence must be documented.
- New configuration options go in `src/config.cpp` and must be documented in
  `refitdb.conf` with a short explanation and the default value. Apply documentation
  changes to the packaged copies too (`pkg/deb/conf/refitdb.conf` and
  `pkg/rpm/refitdb_build/refitdb_rpm/etc/refitdb/refitdb.conf`), which differ from it
  only in paths, daemonization, logging and the DH parameters comment.
- Do not modify vendored code under `deps/` unless the task is specifically about it; such
  changes go in their own `build(...)` commit.

## Open-source hygiene

- Keep changes minimal and focused on the task; do not add unrelated "drive-by" fixes in
  the same commit (propose them separately instead).
- Do not add new third-party dependencies without asking first, and check that their
  license is compatible with the project's BSD-3-Clause license (`COPYING`).
- Never commit credentials, tokens, private keys (including the test certificates
  generated by `utils/gen-test-certs.sh`), internal hostnames or personal data.
- Update user-facing documentation (`README.md`, `refitdb.conf`, release notes) when a change
  affects users.
- Security issues: do not describe exploit details in commit messages or public files.
- Be respectful in all written text, following `CONDUCT`.

## Licensing and provenance

KeyDB is BSD-3-Clause (`COPYING`), and the README announces that RefitDB stays under
BSD-3: write all new code under BSD-3 unless the maintainers decide otherwise. Keep
every existing copyright notice, including in the package copyright files, and keep
the "License" and "Trademarks" sections of `README.md` accurate. Do not use
the names of Redis, Snap Inc. or other contributors to endorse the fork, and do not
present it as the official successor of KeyDB: "KeyDB" is the name of another
project, so never name a new artifact or product "KeyDB". Factual mentions
("RefitDB is a fork of KeyDB") are fine. Keep trademark
statements to the minimum in `README.md`. The Redis trademark policy
(redis.io/legal/trademark-policy, updated 2026-09-15) does not let a fork use the
Redis name in its description, except for the factual sentence "RefitDB includes
code that is based on a fork of Redis® Open Source version 6.2", with the
attribution "Redis is a registered trademark of Redis Ltd. Any rights therein are
reserved to Redis Ltd." on the same page. Never call RefitDB "Redis compatible",
and do not put Redis in a product, package or domain name. For KeyDB, only state
that RefitDB is not affiliated with Snap Inc. or the authors of KeyDB, without
naming a trademark owner.

Porting code from another project (backports):

- Before porting anything, check the license of the source **at the date of the
  commit**, and refuse code that is not BSD-3-compatible.
- Redis: only code under BSD-3 can be ported, which means commits from the `6.2` or
  `7.2` maintenance branches, or from `unstable` before 2024-03-20. Redis code from
  later than that on `unstable` (7.4, 8.x) is RSALv2/SSPLv1/AGPLv3: never copy it,
  even for a small fix. For such fixes, port the equivalent from Valkey (BSD-3) or
  write an independent implementation.
- To check a Redis commit: `gh api repos/redis/redis/compare/<sha>...7.2` (or `...6.2`)
  returns `ahead` or `identical` when the commit is on that branch.
- Name the source project, commit and branch in the commit message, for example
  "as upstream Redis does in f3304e009 (6.2 branch)".

Third-party licenses:

- `deps/README.md` lists the license of every dependency and which binaries link it.
  Update it when adding or upgrading a dependency, and keep the dependency's license
  file in its directory.
- `THIRD-PARTY-NOTICES` reproduces the notices of the third-party code embedded in
  `src/` (lzf, crc16, crc64, mt19937-64, pqsort, siphash, ...) and of the Lua
  libraries in `deps/lua/src`. Update it when such code is added, upgraded or
  removed.
- Binary packages must ship `COPYING`, `THIRD-PARTY-NOTICES` and the license files
  of the dependencies:
  - the Docker images in `/usr/share/doc/refitdb/` (see [Docker images](#docker-images));
  - the DEB packages in `/usr/share/doc/refitdb-tools/licenses/`
    (`refitdb-tools.install`), with a `debian/copyright` that lists every component;
  - the RPM package in `/usr/share/licenses/refitdb/`, copied from the sources by
    `generate_rpms.sh`.

  Keep the lists in `pkg/docker/build.sh`, `pkg/docker/test-image.sh`, both
  `refitdb-tools.install` files and `generate_rpms.sh` in sync with `deps/README.md`.

## Docker images

`pkg/docker/` builds three images from the local sources (run from the repository root;
the build context has no `.git`, so the revision is passed as build arguments):

```sh
docker build -f pkg/docker/Dockerfile \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) -t refitdb .
docker build -f pkg/docker/Dockerfile.distroless \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) -t refitdb:distroless .
docker build -f pkg/docker/Dockerfile.distroless --target distroless-compat \
    --build-arg GIT_SHA1=$(git rev-parse --short=8 HEAD) \
    --build-arg GIT_DIRTY=$(git diff --no-ext-diff | wc -l) -t refitdb:distroless-compat .
pkg/docker/test-image.sh refitdb $(git rev-parse --short=8 HEAD)   # smoke tests
```

- `Dockerfile`: the main image, Alpine 3.25 (GCC 15), dynamically linked, with an
  entrypoint script (`docker-entrypoint.sh`: `REFITDB_PASSWORD`, drops root with su-exec).
- `Dockerfile.distroless`: RefitDB linked statically against musl
  (`REFITDB_LDFLAGS=-static`) on `gcr.io/distroless/static-debian13:nonroot`. No shell,
  no `REFITDB_PASSWORD`, no module loading (no `dlopen` in a static binary).
- `Dockerfile.distroless --target distroless-compat`: the distroless image plus a
  static BusyBox shell for Kubernetes init containers and startup scripts. Its
  applets are a closed list (`pkg/docker/busybox.config`, applied by
  `build-busybox.sh` on top of `allnoconfig`, which ignores `KCONFIG_ALLCONFIG`)
  with no networking applet; `test-image.sh` checks the exact list, so update both
  together. BusyBox is GPL-2.0: the image ships its license and complete source
  in `/usr/share/doc/refitdb/busybox/`. The default target stays the shell-less image.
- Both use `build.sh` (build flags `BUILD_TLS=yes ENABLE_FLASH=yes`). Each Dockerfile
  has its own `<name>.dockerignore`: keep the two in sync.
- Licenses: both images ship `COPYING`, `THIRD-PARTY-NOTICES` and the `deps/`
  licenses; the distroless image also ships the licenses of the statically linked
  Alpine libraries, kept in `pkg/docker/licenses/` with an index of versions and
  sources. Update them when `ALPINE_VERSION` or the linked libraries change.
- Run `test-image.sh` on the three images after any change in `pkg/docker/`, `src/Makefile`
  or `deps/`. It covers startup, non-root user, persistence, FLASH, `REFITDB_PASSWORD`,
  the license files and the BusyBox applet list of `distroless-compat`.
- Build the images one at a time: each build compiles RocksDB, and parallel
  builds can run out of memory.
- Build quirks already handled, do not undo them: RocksDB 7.9.2 needs
  `-include cstdint` with GCC 13+ (`deps/Makefile`); static links need `librocksdb.a`
  before its libraries, `-lgcc_eh` before libunwind, and the server's `zcalloc` renamed to
  `refitdb_zcalloc` (macro in `zmalloc.h`) because zlib has its own `zcalloc`.

## Releases

- `main` keeps `REFITDB_REAL_VERSION` at `255.255.255` in `src/version.h`: it marks a
  development build. A FLASH database written by such a build is refused by the
  releases, which see it as newer.
- Each `x.y` series has a `release/x.y` branch, where the version is set in its own
  commit (`chore(release): x.y.z`). Never merge this commit into `main`.
- Backports: after each `fix` committed on `main`, or brought there from `dev`, ask the
  user whether to backport it to the maintained release branches (`release/7.0`), with a
  recommendation. Do not backport without their agreement.
  - Recommend it for security, crash, data loss, replication and packaging fixes, and
    for the test and CI fixes that the release branch needs to stay green. Do not for
    features, refactors, dependency upgrades and changes of behavior or defaults.
  - The fix goes to `main` first, then to the release branch with `git cherry-pick -x`,
    one commit per fix, with its regression test. Never merge `main` or `dev` into a
    release branch, and never rewrite one.
  - Build and run the relevant tests on the release branch too. If the cherry-pick
    conflicts, say in the commit message what was adapted.
- `redis_version` stays the compatible Redis version (`REDIS_COMPAT_VERSION`), whatever
  the version of RefitDB.
- Pre-releases are written `7.0.0-beta.1`, which `pkg/version.sh` turns into
  `7.0.0~beta.1` for the DEB and RPM packages.
- Preview the notes with `utils/releasetools/release-notes.sh v7.0.0 HEAD` (needs
  `git-cliff`). They come from the commit messages: `feat`, `fix`, `perf`, `build` and
  the `BREAKING CHANGE:` footers are listed.
- The maintainer pushes the branch, waits for the CI, then pushes the tag `v<version>`.
  `packages.yml` checks that it matches `src/version.h`, publishes the images and
  drafts the GitHub release, which the maintainer reviews and publishes. The notes have
  no introduction: the maintainer adds it to the draft.
- Tag only when the CI is green on the release branch, and never move a tag that was
  pushed: its images and packages may be in use. Release a new version instead.

## Known issues

Update this list when one is fixed or found.

- Full test suite (`./runtest --tls --config server-threads 3`): these tests failed
  once each in a full suite run, causes not diagnosed:
  - "Test replication partial resync: ok psync (diskless: yes, disabled,
    reconnect: 1)" (`integration/replication-psync-multimaster`). It did not
    reproduce in 15 runs of the file, 10 of them under CPU load.
  - "BLMOVE (left, right) replication, when blocking against empty list"
    (`integration/replication`): the digests matched but the replica had no
    `lmove` call (`Expected '' to match '*calls=1,*'`). The LPUSH reaching the
    server before the BLMOVE does not explain it: 300 iterations of the scenario
    under CPU load never failed.
  - "Active defrag with active replica" (`unit/memefficiency`): a defrag cycle
    took 550 ms (`$max_latency <= 30`).
  - "MVCC Updates Correctly" (`integration/replication-multimaster-connect`):
    a node did not end with the last write (`Expected 'no' to be equal to
    'yes'`). The test orders two writes on different nodes with a 2 ms
    `after`, which their MVCC timestamps may not resolve under load. It
    passed 5 runs of the file on its own.

  The suite run of December 2026 passed everything else, including the tests
  fixed that month: the crash report tests of `integration/logging` (log
  race), the WAIT tests that stop a replica (`unit/wait`,
  `integration/replication-active`, `pause_process`), "Active defrag big list"
  (now on a fresh server: earlier tests left unmovable fragmentation right at
  its thresholds) and the AOF loading phase of "Active defrag" (its
  fragmentation and hit count thresholds depended on timing; it now checks
  that defrag ran).
- `unit/pendingquerybuf` can hang until the test suite gives up (seen once in a
  TLS full suite run with `server-threads 3`, and in 1 of 16 runs of the file
  under CPU load). A worker thread spins in `writeToClient` while holding the
  replication backlog lock: when a replica still has exactly one backlog size of
  data to receive, `getReplIndexFromOffset` maps its current and end offsets to
  the same index, so the loop writes 0 bytes forever and the replica times out.
  Not fixed yet.
- `./runtest` empties `tests/tmp` when it starts, `--dont-clean` included: copy
  the server logs of a failed run elsewhere before running any other test.
- `unit/memefficiency`, "Active defrag": the AOF loading latency check reads a
  `loading-cron` latency event that KeyDB never records (the event is
  `while-blocked-cron`), so it checks nothing.
- `tests/sentinel/tests/helpers/check_leaked_fds.tcl` can fail the sentinel suite by itself:
  if its sentinel exits while it runs, it writes a Tcl error (`couldn't open
  "/proc/1/status"`) to the `err.txt` of the instance. Seen once in 96 stress runs.
- Run only one `runtest` at a time on a machine: concurrent runs interfere through
  ports and timing and produce misleading failures.
- `integration/multimaster-psync` is not registered in `::all_tests` and is flaky on
  its own: it hangs or fails on about half of the runs ("2 node cluster heals after
  multimaster psync").
- `--only` does not work on `integration/replication`: skipped tests leave state that
  a later test waits for ("replica didn't sync in time"). To run one of its tests,
  copy it into a temporary test file and run that file with `--single`.
- Latent: `processUnblockedClients` and `processClients` hold `c->lock` in a
  `std::unique_lock` around command execution. If a command ever frees its own client
  synchronously, the guard unlocks freed memory (`freeClient` deletes a client whose
  lock is still held). No such path is known: self-kills, the master client and
  replicas are freed asynchronously. Keep it that way, or release the guard on a dead
  client.
- `integration/aof-race` is not registered in `::all_tests` and fails on unmodified
  code ("Expected '20000' to be equal to ''").
- FLASH builds (`ENABLE_FLASH=yes`): `./runtest --flash` on `unit/type/zset` and
  `unit/type/list` crashes in `rocksdb::DBImpl::GetImpl` after `DEBUG RELOAD`, on
  unmodified code.
- FLASH builds: `integration/replication-psync-flash` fails about 1 run in 3, on
  unmodified code too: a master/replica `DEBUG DIGEST` mismatch in a random psync
  variant, or a server that stops answering ("I/O error reading reply"). Compare
  with `main` over several runs before calling a failure a regression.
- The C unit tests (`REDIS_TEST`, `refitdb-server test <name>`) do not compile: errors
  in `sds.c`, `ziplist.c` and `dict.cpp`. No CI job builds them.
- `unit/violations` is not in `::all_tests`: it checks 2-4 GB values and needs about
  10 GB of memory. Run it by hand (`./runtest --single unit/violations`) after a
  change to length handling.
- There is no RefitDB documentation site: do not link to `docs.keydb.dev`, run by the
  former maintainers of KeyDB. `refitdb.conf` documents every option.
- Not ported on purpose: Redis 6.2.22 flags `SUBSCRIBE` and `PSUBSCRIBE` `use-memory`
  (5c4246b554d9), so a client cannot grow memory with subscriptions past `maxmemory`.
  Valkey 7.2 does not, and with it a Sentinel cannot subscribe to the hello channel
  of a full `noeviction` master (the master shows as `disconnected`). Do not port it
  without revisiting that trade-off.
- Not ported yet, pending a maintainers' decision: Redis #9449 (7f88923b, BSD-3),
  which hashes every character of Lua strings (`deps/lua/src/lstring.c` hashes one
  out of `(l>>5)+1`, which allows hash collision attacks on long strings). It changes
  the iteration order of `pairs()`, which scripts may rely on.
- `deps/Makefile`: the SunOS block (`LUA_CFLAGS= -D__C99FEATURES__=1`) never applies.
  Its tab-indented line follows a rule, so make reads it as a recipe line of that rule.
  The same holds for any variable assignment there: do not indent it with a tab.

## Workflow summary

1. Understand the issue; read the relevant code and existing tests.
2. For a bug: write a failing regression test. For a feature: write tests alongside it.
3. Implement the smallest correct change.
4. Build with warnings as errors and run the relevant tests.
5. Commit each logical change separately with a Conventional Commits message.
6. Stop there: do **not** push. Summarize the commits created and the test results.
