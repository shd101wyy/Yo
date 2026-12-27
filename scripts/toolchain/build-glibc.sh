#!/bin/sh
# Builds what a program needs to be linked against glibc, for Linux x86_64 and aarch64, and the kernel's user headers
# (plans/backlog/BUNDLED_TOOLCHAIN.md §5.2). Runs INSIDE the Debian image that toolchain.lock pins, as root, on x86_64,
# from the repository root. `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-glibc.sh <glibc source dir> <Linux source dir> <build dir> <output dir>
#
# glibc is built with gcc, which is what this version of it supports; clang and lld make nothing here. Writes into
# <output dir>/<arch>/:
#   kernel/                     the kernel's user headers
#   include/                    glibc's headers and the kernel's
#   lib/                        crt1.o, Scrt1.o, crti.o, crtn.o, libc_nonshared.a
#   symbols/<soname>            `readelf --dyn-syms` of each shared object: scripts/toolchain/glibc-stubs.py makes the
#                               stubs from it. No shared object is copied
set -eu

GLIBC=$1
LINUX=$2
BUILD=$3
OUT=$4
JOBS=${JOBS:-$(nproc)}

# One day of Debian's archive: every package version is that day's.
day=$(awk '$1 == "debian-snapshot" { print $2 }' toolchain.lock)
rm -rf /etc/apt/sources.list /etc/apt/sources.list.d/*
for suite in "debian/$day bullseye" "debian-security/$day bullseye-security"; do
  echo "deb [check-valid-until=no] http://snapshot.debian.org/archive/$suite main"
done >/etc/apt/sources.list
apt-get -o Acquire::Retries=5 update -q
apt-get -o Acquire::Retries=5 install -q -y --no-install-recommends \
  gcc libc6-dev gcc-aarch64-linux-gnu libc6-dev-arm64-cross make bison gawk python3 rsync

one() {
  arch=$1
  karch=$2
  out=$OUT/$arch
  mkdir -p "$BUILD/$arch" "$BUILD/$arch-kernel" "$out/lib" "$out/symbols"
  make -C "$LINUX" -j "$JOBS" O="$BUILD/$arch-kernel" ARCH="$karch" INSTALL_HDR_PATH="$out/kernel" headers_install
  mv "$out/kernel/include" "$out/kernel.headers"
  rm -rf "$out/kernel"
  mv "$out/kernel.headers" "$out/kernel"

  # No -g, and no path of this machine in an object. 5.6 is the kernel the runtime needs anyway, but glibc's own floor is
  # left as it is: it only changes what glibc does by itself.
  cd "$BUILD/$arch"
  "$GLIBC/configure" --prefix=/usr --build=x86_64-linux-gnu --host="$arch-linux-gnu" \
    --with-headers="$out/kernel" --disable-werror --disable-nscd --disable-profile \
    libc_cv_slibdir=/lib libc_cv_rtlddir=/lib \
    CC="$arch-linux-gnu-gcc" CFLAGS="-O2 -ffile-prefix-map=$GLIBC=glibc -ffile-prefix-map=$BUILD=build"
  make -j "$JOBS"
  # One goal: `install` holds the headers and the libraries, and two goals at once write the same files.
  make -j "$JOBS" install_root="$BUILD/$arch-root" install
  cd - >/dev/null

  cp -R "$BUILD/$arch-root/usr/include" "$out/include"
  cp -R "$out/kernel/." "$out/include/"
  for f in crt1.o Scrt1.o crti.o crtn.o libc_nonshared.a; do
    "$arch-linux-gnu-objcopy" --strip-debug "$BUILD/$arch-root/usr/lib/$f" "$out/lib/$f"
  done
  for so in libc.so.6 libm.so.6 libpthread.so.0 libdl.so.2 librt.so.1 libutil.so.1 libresolv.so.2 "$3"; do
    readelf --dyn-syms -W "$BUILD/$arch-root/lib/$so" >"$out/symbols/$so"
  done
}

one x86_64 x86_64 ld-linux-x86-64.so.2
one aarch64 arm64 ld-linux-aarch64.so.1
if [ -n "${OWNER:-}" ]; then chown -R "$OWNER" "$OUT"; fi
