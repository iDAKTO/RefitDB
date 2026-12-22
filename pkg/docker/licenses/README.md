# System library licenses

`Dockerfile.distroless` links these Alpine Linux libraries statically into
the RefitDB binaries, and copies the static `tini` binary, so the distroless
image ships their licenses in `/usr/share/doc/refitdb/system/`. Alpine
packages do not include these texts: they are copied here from the upstream
sources of the versions in Alpine 3.25.

| Library             | Alpine package (3.25)   | License                                   | Source of the license text |
|---------------------|-------------------------|-------------------------------------------|----------------------------|
| bzip2 (libbz2)      | bzip2 1.0.8-r6          | bzip2-1.0.6 (BSD-like)                    | `LICENSE`, tag bzip2-1.0.8 (sourceware.org/git/bzip2.git) |
| GCC runtime (libstdc++, libgcc) | gcc 15.2.0-r9 | GPL-3.0-or-later with the GCC Runtime Library Exception 3.1 | `COPYING3`, `COPYING.RUNTIME`, tag releases/gcc-15.2.0 |
| libucontext         | libucontext 1.5.2-r0    | ISC                                       | `LICENSE`, tag libucontext-1.5.2 |
| libunwind           | libunwind 1.8.3-r0      | MIT                                       | `LICENSE`, tag v1.8.3 |
| libuuid             | util-linux 2.42.4-r3    | BSD-3-Clause                              | `Documentation/licenses/COPYING.BSD-3-Clause`, tag v2.42.4 (referenced by `libuuid/COPYING`) |
| lz4 (liblz4)        | lz4 1.10.0-r1           | BSD-2-Clause                              | `lib/LICENSE`, tag v1.10.0 |
| musl                | musl 1.2.6-r7           | MIT                                       | `COPYRIGHT`, tag v1.2.6 (git.musl-libc.org/cgit/musl) |
| OpenSSL (libssl, libcrypto) | openssl 3.5.10-r0 | Apache-2.0                              | `LICENSE.txt`, tag openssl-3.5.10 |
| snappy              | snappy 1.2.2-r0         | BSD-3-Clause                              | `COPYING`, tag 1.2.2 |
| tini                | tini-static 0.19.0-r3   | MIT                                       | `LICENSE`, tag v0.19.0 |
| xz (liblzma)        | xz 5.8.5-r0             | 0BSD                                      | `COPYING`, `COPYING.0BSD`, tag v5.8.5 |
| zlib                | zlib 1.4-r0             | Zlib                                      | `LICENSE`, tag v1.4 |
| zstd (libzstd)      | zstd 1.6.0-r1           | BSD-3-Clause (or GPL-2.0)                 | `LICENSE`, tag v1.6.0 |

When `ALPINE_VERSION` or the list of linked libraries changes, check these
licenses again and update the texts and this table.
