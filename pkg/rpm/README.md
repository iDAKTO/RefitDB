### Generate RPM files for the generated binaries

After making the binaries you can run the following script

Usage: 
```
$ cd RefitDB/pkg/rpm
$ sudo ./generate_rpms.sh
```

This rpm script is currently tested on centos 7 and centos 8 builds

Dependencies:
```
yum install -y scl-utils centos-release-scl rpm-build
```

### Build in a container

`build-packages.sh` installs the build dependencies, builds the binaries with
TLS and FLASH support and runs `generate_rpms.sh`, as root, on an Enterprise
Linux 9 compatible system. The CI runs it from the root of the sources (with
the `deps/rocksdb` submodule checked out):

```
$ docker run --rm -v "$PWD":/src:ro -v "$PWD/out":/out -w /src \
      rockylinux/rockylinux:9 pkg/rpm/build-packages.sh /out
```
