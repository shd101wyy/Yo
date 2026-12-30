#!/bin/sh
# The Linux and WebAssembly libraries of a host that does not build them: they do not depend on the host, so they are the
# files of the Linux archive of the same toolchain (plans/backlog/BUNDLED_TOOLCHAIN.md §5).
#
#   sh scripts/toolchain/sysroots-of-archive.sh <yo-toolchain-<id>-x86_64-unknown-linux-musl.tar.xz> <output dir>
#
# Writes common/ as build-sysroots.sh does, and NOTICES/ with the archive's licence texts.
set -eu
mkdir -p "$2/archive" "$2/common"
tar xf "$1" -C "$2/archive" --strip-components=1
cd "$2"
mv archive/sysroot archive/runtime common/
mkdir -p common/lib/clang
mv archive/lib/clang/* common/lib/clang/
rm -r common/lib/clang/*/include common/lib/clang/*/share
# A sanitizer's runtime is for programs of the machine it is brought to.
find common/lib/clang -name 'libclang_rt.*' ! -name 'libclang_rt.builtins.a' -exec rm {} +
mv archive/NOTICES NOTICES
# In the Linux executable alone: GCC's C++ library.
rm -f NOTICES/gcc-runtime-exception.txt NOTICES/gpl-3.0.txt NOTICES/llvm-third-party-licences.txt
rm -r archive
