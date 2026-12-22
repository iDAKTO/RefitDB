# BusyBox in the distroless-compat image

The `distroless-compat` RefitDB image contains BusyBox (`/usr/bin/busybox` and
one symbolic link per applet in `/usr/bin`, also reached through `/bin`), a
minimal shell and set of utilities for init containers and startup scripts.
BusyBox is a separate program from RefitDB, distributed under the GNU General
Public License version 2 (`LICENSE`).

As the GPL requires, this directory holds the complete corresponding source
of the binary:

- `busybox-<version>.tar.bz2`: the unmodified upstream release, from
  https://busybox.net/downloads/;
- `busybox-patches/`: the security fixes applied to it, taken from the Debian
  package 1:1.38.0-3 (each patch names its author and origin; GPL version 2,
  like BusyBox). The vulnerabilities named in these files are fixed in this
  binary, although it still reports the version of the unpatched release;
- `busybox.config`: the options enabled on top of `make allnoconfig`;
- `busybox-<version>.config`: the resulting full `.config`;
- `build-busybox.sh`: the script that applies the patches and the
  configuration, builds a
  static binary (against musl, whose license is in
  `/usr/share/doc/refitdb/system/musl/`) and installs the applet links.

To rebuild the same binary on Alpine Linux, with `gcc`, `linux-headers`,
`make`, `musl-dev` and `patch` installed:

```sh
tar -xjf busybox-<version>.tar.bz2
./build-busybox.sh busybox-<version> busybox.config /path/to/rootfs
```

The applet list is restricted on purpose: it has no networking applet
(`wget`, `nc`, `telnet`, `ping`, `nslookup`, `ip`...) and nothing that
changes privileges or mounts file systems (`su`, `mount`...).
