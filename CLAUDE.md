# CLAUDE.md

Guidance for Claude Code when working in this repository.

KeyDB is a high-performance, multithreaded fork of Redis, written mostly in C and C++
(`src/`), with a Tcl-based test suite (`tests/`). It is an open-source project hosted on
GitHub: every change should be easy to review, well tested, and consistent with existing code.

## Hard rules

These rules are mandatory and override any default behavior.

1. **English only.** Everything you produce must be in English: code, identifiers,
   comments, commit messages, documentation, test names, log and error messages.
   This applies even when the user talks to you in another language.
2. **Commit locally, never push.** You may create local commits. You must **never** run
   `git push` (in any form, to any remote), force-update remote refs, open pull requests,
   or otherwise publish changes. The maintainer pushes manually.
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
| `ci`       | CI configuration (`.github/workflows/`, `ci.yaml`, ...)    |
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
make KEYDB_CFLAGS='-Werror' KEYDB_CXXFLAGS='-Werror' -j$(nproc)   # as in CI
make distclean                                    # full clean, including deps
```

CI (`.github/workflows/ci.yml`) builds with `-Werror`: new code must compile without
warnings. Build dependencies on Debian/Ubuntu are listed in the CI workflow.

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
- Consider both single-threaded and `--config server-threads N` behavior: KeyDB is
  multithreaded and many bugs only show up under concurrency.
- Report test results honestly. If a test fails, is flaky or could not be run (missing
  dependency, environment limit), say so explicitly; never claim a change is tested
  without running the tests.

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
- Keep public behavior compatible with Redis where KeyDB claims compatibility; any
  deliberate divergence must be documented.
- New configuration options go in `src/config.cpp` and must be documented in
  `keydb.conf` with a short explanation and the default value.
- Do not modify vendored code under `deps/` unless the task is specifically about it; such
  changes go in their own `build(...)` commit.

## Open-source hygiene

- Keep changes minimal and focused on the task; do not add unrelated "drive-by" fixes in
  the same commit (propose them separately instead).
- Do not add new third-party dependencies without asking first, and check that their
  license is compatible with the project's BSD-3-Clause license (`COPYING`).
- Never commit credentials, tokens, private keys (including the test certificates
  generated by `utils/gen-test-certs.sh`), internal hostnames or personal data.
- Update user-facing documentation (`README.md`, `keydb.conf`, release notes) when a change
  affects users.
- Security issues: do not describe exploit details in commit messages or public files.
- Be respectful in all written text, following `CONDUCT`.

## Workflow summary

1. Understand the issue; read the relevant code and existing tests.
2. For a bug: write a failing regression test. For a feature: write tests alongside it.
3. Implement the smallest correct change.
4. Build with warnings as errors and run the relevant tests.
5. Commit each logical change separately with a Conventional Commits message.
6. Stop there: do **not** push. Summarize the commits created and the test results.
