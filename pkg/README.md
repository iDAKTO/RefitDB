### RefitDB packages

This directory contains what builds the RefitDB packages and images:

- [deb](deb/README.md): Debian and Ubuntu source and binary packages, built
  from `debian_dh9` on Ubuntu xenial and Debian stretch and from `debian`
  elsewhere.
- [rpm](rpm/README.md): RPM package, from binaries already built in `src/`.
- [docker](docker/README.md): Docker images, built from the local sources.

`test-packages.sh` installs the DEB or RPM packages of a directory in a fresh
container, checks that the programs and the server work and that the license
files are installed, then removes them.
