#!/usr/bin/env python3
"""Puts one host's toolchain together and packs it (plans/backlog/BUNDLED_TOOLCHAIN.md §3).

  python3 -I scripts/toolchain/assemble.py <host triple> <yo-cc tree> <sysroots> <sources dir> <output dir>

Run from the repository root. <sysroots> is the output of build-sysroots.sh; <sources dir> holds the unpacked archives
of toolchain.lock, for their licence texts. Writes the tree and its .tar.xz into <output dir>. The archive depends on the
files alone: no time, no owner, names in order.

For a macOS host <sysroots> is the output of sysroots-of-archive.sh with that of build-runtimes-macos.sh copied over it.
Nothing of Apple's SDK may be in it: `origin` knows no such file, and an unknown file stops the script.
"""
import hashlib
import lzma
import os
import shutil
import sys
import tarfile
from pathlib import Path

NOTICES = {
    "llvm.txt": "llvm/llvm/LICENSE.TXT",
    "clang.txt": "llvm/clang/LICENSE.TXT",
    "lld.txt": "llvm/lld/LICENSE.TXT",
    "compiler-rt.txt": "llvm/compiler-rt/LICENSE.TXT",
    "libunwind.txt": "llvm/libunwind/LICENSE.TXT",
    "musl.txt": "musl/COPYRIGHT",
    "glibc-lgpl-2.1.txt": "glibc/COPYING.LIB",
    "glibc-licenses.txt": "glibc/LICENSES",
    "linux.txt": "linux/COPYING",
    "linux-gpl-2.0.txt": "linux/LICENSES/preferred/GPL-2.0",
    "linux-syscall-note.txt": "linux/LICENSES/exceptions/Linux-syscall-note",
    "wasi-libc.txt": "wasi-libc/LICENSE",
    "wasi-libc-apache-llvm.txt": "wasi-libc/LICENSE-APACHE-LLVM",
    "wasi-libc-mit.txt": "wasi-libc/LICENSE-MIT",
    "wasi-libc-musl.txt": "wasi-libc/libc-top-half/musl/COPYRIGHT",
}
MACOS_NOTICES = {
    "libcxx.txt": "llvm/libcxx/LICENSE.TXT",
    "libcxxabi.txt": "llvm/libcxxabi/LICENSE.TXT",
}
LLVM = "Apache-2.0 WITH LLVM-exception"


def origin(path, macos):
    """(the pin of toolchain.lock, the licence) of a file of the tree."""
    parts = path.split("/")
    if parts[0] == "bin" and macos:
        return "llvm, with its libc++, zlib and zstd", f"{LLVM}; Zlib; BSD-3-Clause"
    if parts[0] == "bin":
        return "llvm, with musl, mimalloc, zlib, zstd and gcc's libstdc++", (
            f"{LLVM}; MIT; Zlib; BSD-3-Clause; GPL-3.0 WITH GCC-exception-3.1"
        )
    if parts[0] == "lib":
        return "llvm", LLVM
    if parts[0] == "runtime":
        return "mimalloc", "MIT"
    if parts[0] == "NOTICES":
        return "the licence texts", "-"
    if parts[1].endswith("-musl"):
        return ("musl or linux", "MIT, or GPL-2.0 WITH Linux-syscall-note") if parts[2] == "include" else ("musl", "MIT")
    if parts[1].endswith("-gnu"):
        if parts[2] == "include":
            return "glibc or linux", "LGPL-2.1-or-later, or GPL-2.0 WITH Linux-syscall-note"
        if ".so" in parts[3]:
            return "scripts/toolchain/glibc-stubs.py", "names only, no code"
        return "glibc", "LGPL-2.1-or-later with the linking exception of its start files"
    if parts[1] == "wasm32-wasip1":
        return "wasi-libc", f"{LLVM}, MIT, BSD"
    raise SystemExit(f"no origin for {path}")


def main():
    triple, yo_cc, sysroots, sources, out = sys.argv[1], *(Path(a) for a in sys.argv[2:6])
    pins = [line.split() for line in open("toolchain.lock") if line.strip() and not line.startswith("#")]
    ident = next(p[1] for p in pins if p[0] == "toolchain-id")
    name = f"yo-toolchain-{ident}-{triple}"
    tree = out / name
    shutil.rmtree(tree, ignore_errors=True)
    arch = triple.split("-")[0]
    macos = triple.endswith("-apple-darwin")
    parts = [yo_cc, sysroots / "common"]
    # A sanitizer's runtime is brought for the host's own targets alone.
    parts += sorted((sysroots / "sanitizers").glob(f"{arch}-apple-darwin" if macos else f"{arch}-*-linux-*"))
    for part in parts:
        shutil.copytree(part, tree, symlinks=True, dirs_exist_ok=True)
    notices = tree / "NOTICES"
    notices.mkdir()
    if macos:
        shutil.copytree(sysroots / "NOTICES", notices, dirs_exist_ok=True)
    else:
        shutil.copyfile("vendor/mimalloc/LICENSE", notices / "mimalloc.txt")
        for text in Path("scripts/toolchain/notices").iterdir():
            shutil.copyfile(text, notices / f"{text.name}.txt")
    for to, source in (MACOS_NOTICES if macos else NOTICES).items():
        shutil.copyfile(sources / source, notices / to)

    if macos:
        # A Mac's disk keeps one of two names that differ in case alone. Linux's netfilter headers have such pairs, and
        # half of a pair includes the other half: both go.
        folded = {}
        for path in sorted(p for p in tree.rglob("*") if p.is_file()):
            folded.setdefault(path.relative_to(tree).as_posix().lower(), []).append(path)
        for pair in (paths for paths in folded.values() if len(paths) > 1):
            for path in pair:
                if "/include/linux/netfilter" not in path.as_posix():
                    raise SystemExit(f"{path} has a twin that differs in case alone")
                print(f"left out: {path.relative_to(tree)}")
                path.unlink()

    files = sorted(p.relative_to(tree).as_posix() for p in tree.rglob("*") if not p.is_dir() or p.is_symlink())
    # The lines `*-macos` are tools; zlib and zstd are Alpine's in the Linux executable (`apk`).
    skip = ("cmake-macos", "ninja-macos") if macos else ("cmake-macos", "ninja-macos", "zlib", "zstd")
    urls = {p[0]: p[3] for p in pins if len(p) > 3 and p[3].startswith("http") and p[0] not in skip}
    with open(tree / "manifest.tsv", "w") as manifest:
        manifest.write(f"# {name}\n# file, SHA-256 (or -> the file a link names), origin, licence\n")
        for pin, url in urls.items():
            manifest.write(f"# {pin}: {url}\n")
        for path in files:
            file = tree / path
            if file.is_symlink():
                what = f"-> {os.readlink(file)}"
            else:
                what = hashlib.sha256(file.read_bytes()).hexdigest()
            manifest.write("\t".join((path, what, *origin(path, macos))) + "\n")

    archive = out / f"{name}.tar.xz"

    def plain(info):
        info.mtime = 0
        info.uid = info.gid = 0
        info.uname = info.gname = ""
        info.mode = 0o755 if info.isdir() or info.mode & 0o100 else 0o644
        return info

    with lzma.open(archive, "wb", preset=9 | lzma.PRESET_EXTREME) as xz:
        with tarfile.open(fileobj=xz, mode="w|", format=tarfile.USTAR_FORMAT) as tar:
            tar.add(tree, arcname=name, recursive=False, filter=plain)
            for path in sorted(tree.rglob("*")):
                tar.add(path, arcname=f"{name}/{path.relative_to(tree).as_posix()}", recursive=False, filter=plain)
    size, digest = archive.stat().st_size, hashlib.sha256(archive.read_bytes()).hexdigest()
    raw = sum(p.stat().st_size for p in tree.rglob("*") if p.is_file() and not p.is_symlink())
    print(f"{archive.name}: {size} bytes, {raw} unpacked, {len(files)} files\n{digest}")


main()
