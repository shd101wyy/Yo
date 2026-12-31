#!/usr/bin/env python3
"""Puts one host's toolchain together and packs it (plans/backlog/BUNDLED_TOOLCHAIN.md §3).

  python3 -I scripts/toolchain/assemble.py <host triple> <yo-cc tree> <sysroots> <sources dir> <output dir>

Run from the repository root. <sysroots> is the output of build-sysroots.sh; <sources dir> holds the unpacked archives
of toolchain.lock, for their licence texts. Writes the tree and its .tar.xz into <output dir>. The archive depends on the
files alone: no time, no owner, names in order.

For a macOS host <sysroots> is the output of sysroots-of-archive.sh with that of build-runtimes-macos.sh copied over it.
For a Windows host it is the output of sysroots-of-archive.sh, and the archive has no links: `yo` makes them (§10.1, W3).

  python3 -I scripts/toolchain/assemble.py --check <tree>

Only checks a tree. Both ways refuse one with anything of Apple's SDK (`apple_sdk`), or with a file whose origin and
licence nobody has written down (`origin`).
"""
import hashlib
import lzma
import os
import re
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
    "mingw-w64.txt": "mingw-w64/COPYING",
    "mingw-w64-runtime.txt": "mingw-w64/COPYING.MinGW-w64-runtime/COPYING.MinGW-w64-runtime.txt",
    "mingw-w64-disclaimer.txt": "mingw-w64/DISCLAIMER",
    "mingw-w64-public-domain.txt": "mingw-w64/DISCLAIMER.PD",
}
# Of a yo-cc with LLVM's own libc++, which is every one but the Linux one.
LIBCXX_NOTICES = {
    "libcxx.txt": "llvm/libcxx/LICENSE.TXT",
    "libcxxabi.txt": "llvm/libcxxabi/LICENSE.TXT",
}
# Code of others inside LLVM that is linked into yo-cc on macOS and on Windows: a licence file, or a source file whose first comments are
# one. The Linux executable has GCC's C++ library too, and its text is scripts/toolchain/notices/llvm-third-party-licences.
# MSVCSetupApi.h (MIT) is compiled by MSVC alone: an executable that is built with it needs that text as well.
LLVM_THIRD_PARTY = [
    "llvm/llvm/lib/Support/xxhash.cpp",
    "llvm/llvm/include/llvm/Support/xxhash.h",
    "llvm/llvm/lib/Support/BLAKE3/LICENSE",
    "llvm/llvm/lib/Support/COPYRIGHT.regex",
    "llvm/llvm/lib/Support/regcomp.c",
    "llvm/llvm/lib/Support/regstrlcpy.c",
    "llvm/llvm/lib/Support/ConvertUTF.cpp",
    "llvm/llvm/lib/Support/UnicodeNameToCodepointGenerated.cpp",
    "llvm/llvm/lib/Support/MD5.cpp",
    "llvm/libcxx/src/ryu/d2s.cpp",
]
# Of mingw-w64's libraries, whose own list of licences (mingw-w64-runtime.txt) leaves it out.
MINGW_THIRD_PARTY = ["mingw-w64/mingw-w64-crt/stdio/strtok_r.c"]
LLVM = "Apache-2.0 WITH LLVM-exception"


TOOLS = {"yo-cc", "ld.lld", "ld64.lld", "lld-link", "wasm-ld", "llvm-symbolizer", "dsymutil"}


def apple_sdk(path, data):
    """Why a file is one of Apple's SDK, which nobody but Apple may give away, or None (BUNDLED_TOOLCHAIN.md §5.5)."""
    parts = path.lower().split("/")
    if path.lower().endswith(".tbd"):
        return "a .tbd file"
    if any(p.endswith((".sdk", ".framework", ".xctoolchain", ".platform")) or p in ("sdks", "frameworks") for p in parts):
        return "a path of an Apple SDK"
    if parts[0] == "sysroot" and ("apple" in parts[1] or "darwin" in parts[1] or "macos" in parts[1]):
        return "a sysroot of a macOS target"
    if b"@APPLE_" in data and b"LICENSE_HEADER" in data:
        return "a header under Apple's licence"
    return None


def origin(path, host):
    """(the pin of toolchain.lock, the licence) of a file of the tree. A file it does not know stops the script."""
    parts = path.split("/")
    if (parts[0] == "bin" and (len(parts) != 2 or parts[1] not in ({"yo-cc.exe"} if host == "windows" else TOOLS))) or (parts[0] == "lib" and parts[1] != "clang"):
        raise SystemExit(f"no origin for {path}")
    if parts[0] == "bin" and host == "macos":
        return "llvm, with its libc++ and compiler-rt, zlib and zstd (NOTICES/yo-cc.txt)", f"{LLVM}; Zlib; BSD-3-Clause"
    if parts[0] == "bin" and host == "windows":
        return "llvm, with its libc++, libunwind and compiler-rt, mingw-w64, zlib and zstd (NOTICES/yo-cc.txt)", (
            f"{LLVM}; ZPL-2.1; Zlib; BSD-3-Clause; MIT"
        )
    if parts[0] == "bin":
        return "llvm, with musl, mimalloc, zlib, zstd and gcc's libstdc++", (
            f"{LLVM}; MIT; Zlib; BSD-3-Clause; GPL-3.0 WITH GCC-exception-3.1"
        )
    if parts[0] == "lib":
        return "llvm", LLVM
    if parts[0] == "runtime":
        return "mimalloc", "MIT"
    if path == "manifest.tsv":
        return "scripts/toolchain/assemble.py", "-"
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
    if parts[1] == "windows-gnullvm":
        if parts[2] == "include":
            return "mingw-w64, some of them by way of Wine", "ZPL-2.1, public domain, LGPL-2.1-or-later, MIT, BSD (each names its own)"
        return "mingw-w64", "ZPL-2.1, public domain, MIT, BSD (NOTICES/mingw-w64-*.txt)"
    raise SystemExit(f"no origin for {path}")


def host_of(name):
    """linux, macos or windows, of an archive's name or a triple."""
    return "macos" if "-apple-darwin" in name else "windows" if "-windows-" in name else "linux"


def home_path(data):
    """A path in somebody's home directory: that of the machine a file was built on. Alpine's own are in the Linux `yo-cc`."""
    for found in re.finditer(rb"/(?:Users|home)/[\w.-]+/[\w./+-]*", data):
        if not found.group().startswith(b"/home/buildozer/aports/"):
            return found.group()[:200].decode("ascii", "replace")
    return None


def entries(tree, host):
    """The lines of the manifest: every file with its hash, its origin and its licence. Stops at a file that may not be here."""
    files = sorted(p.relative_to(tree).as_posix() for p in tree.rglob("*") if not p.is_dir() or p.is_symlink())
    for path in files:
        file = tree / path
        data = b"" if file.is_symlink() else file.read_bytes()
        why = apple_sdk(path, data)
        if not why and host == "windows" and file.is_symlink():
            why = "a link, which Windows makes for an administrator alone"
        if not why and home_path(data):
            why = f"it has the path {home_path(data)} inside"
        if why:
            raise SystemExit(f"{path} may not be in the archive: {why}")
        what = f"-> {os.readlink(file)}" if file.is_symlink() else hashlib.sha256(data).hexdigest()
        where, licence = origin(path, host)
        if not where or not licence:
            raise SystemExit(f"{path} has no origin or no licence")
        yield path, what, where, licence


def third_party(sources, names, out):
    """The licence texts of `names`, one after the other, under the line `out`."""
    for name in names:
        text = (sources / name).read_text(encoding="utf-8")
        if name.endswith((".c", ".cpp", ".h")):
            text = re.split(r"^(?:#|namespace|static|extern)", text, maxsplit=1, flags=re.M)[0].strip() + "\n"
        if len(text) < 200:
            raise SystemExit(f"{name}: no licence at its top")
        out += f"\n{'=' * 100}\n{name.removeprefix('llvm/')}\n{'=' * 100}\n{text}"
    return out


def linked_into(pins, host):
    """What the executable for macOS or Windows is made of, for a reader."""
    version = {p[0]: p[1] for p in pins if len(p) > 1}
    llvm = f"LLVM {version['llvm']}"
    rows = [
        ("clang, lld and LLVM's tools", llvm, "Apache-2.0 WITH LLVM-exception", "clang.txt, lld.txt, llvm.txt"),
        ("code of others inside them", llvm, "see the file", "llvm-third-party.txt"),
        ("libc++ and libc++abi", llvm, "Apache-2.0 WITH LLVM-exception", "libcxx.txt, libcxxabi.txt"),
        ("compiler-rt's builtins", llvm, "Apache-2.0 WITH LLVM-exception", "compiler-rt.txt"),
        ("zlib", version["zlib"], "Zlib", "zlib.txt"),
        ("zstd", version["zstd"], "BSD-3-Clause", "zstd.txt"),
    ]
    if host == "windows":
        rows += [
            ("libunwind", llvm, "Apache-2.0 WITH LLVM-exception", "libunwind.txt"),
            ("mingw-w64's start files", version["mingw-w64"], "ZPL-2.1 and others", "mingw-w64.txt, mingw-w64-runtime.txt"),
        ]
    out = "bin/yo-cc is one executable. This is linked into it, from the sources that manifest.tsv names:\n\n"
    out += "".join(f"  {what:<30} {which:<14} {licence:<32} {file}\n" for what, which, licence, file in rows)
    if host == "windows":
        return out + "\nIt loads libraries of Windows alone, which are not here. Nothing of Microsoft's is here.\n"
    return out + (
        "\nIt loads two libraries of macOS, which are not here: libSystem and CoreFoundation.\n"
        "Nothing of Apple's SDK is here. A program for macOS is built with the SDK of the machine.\n"
    )


def main():
    if sys.argv[1] == "--check":
        tree = Path(sys.argv[2])
        count = sum(1 for _ in entries(tree, host_of(tree.resolve().name)))
        if not count:
            sys.exit(f"{tree}: no files. --check reads an unpacked toolchain, not an archive")
        print(f"{tree}: {count} files, each with an origin and a licence, and none of Apple's SDK")
        return
    triple, yo_cc, sysroots, sources, out = sys.argv[1], *(Path(a) for a in sys.argv[2:6])
    pins = [line.split() for line in open("toolchain.lock") if line.strip() and not line.startswith("#")]
    ident = next(p[1] for p in pins if p[0] == "toolchain-id")
    name = f"yo-toolchain-{ident}-{triple}"
    tree = out / name
    shutil.rmtree(tree, ignore_errors=True)
    arch = triple.split("-")[0]
    host = host_of(triple)
    parts = [yo_cc, sysroots / "common"]
    # A sanitizer's runtime is brought for the host's own targets alone.
    parts += sorted((sysroots / "sanitizers").glob({"macos": f"{arch}-apple-darwin", "windows": f"{arch}-*-windows-*"}.get(host, f"{arch}-*-linux-*")))
    for part in parts:
        shutil.copytree(part, tree, symlinks=True, dirs_exist_ok=True)
    notices = tree / "NOTICES"
    notices.mkdir()
    if host != "linux":
        shutil.copytree(sysroots / "NOTICES", notices, dirs_exist_ok=True)
    else:
        shutil.copyfile("vendor/mimalloc/LICENSE", notices / "mimalloc.txt")
        for text in Path("scripts/toolchain/notices").iterdir():
            shutil.copyfile(text, notices / f"{text.name}.txt")
        # That text names the versions it was written for.
        llvm = next(p[1] for p in pins if p[0] == "llvm")
        gcc = next(p[2].split("-")[0] for p in pins if p[:2] == ["apk", "gcc"])
        listed = Path("scripts/toolchain/notices/llvm-third-party-licences").read_text(encoding="utf-8")
        if f"LLVM {llvm} " not in listed or f"GCC {gcc}" not in listed:
            raise SystemExit(f"notices/llvm-third-party-licences is not the list for LLVM {llvm} and GCC {gcc}")
    for to, source in (LIBCXX_NOTICES if host != "linux" else NOTICES).items():
        shutil.copyfile(sources / source, notices / to)
    if host != "linux":
        what = "Code of others inside LLVM and libc++ that is linked into bin/yo-cc, with its licence.\n"
        (notices / "llvm-third-party.txt").write_text(third_party(sources, LLVM_THIRD_PARTY, what), encoding="utf-8")
        (notices / "yo-cc.txt").write_text(linked_into(pins, host), encoding="utf-8")
    else:
        what = "Code of others in mingw-w64's libraries that mingw-w64-runtime.txt does not name, with its licence.\n"
        (notices / "mingw-w64-third-party.txt").write_text(third_party(sources, MINGW_THIRD_PARTY, what), encoding="utf-8")

    if host != "linux":
        # A disk of a Mac or of Windows keeps one of two names that differ in case alone. Linux's netfilter headers have such pairs, and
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

    # Before the manifest is there: it does not name itself.
    lines = list(entries(tree, host))
    # The lines `*-macos` are tools; zlib and zstd are Alpine's in the Linux executable (`apk`).
    skip = ("cmake-macos", "ninja-macos") if host != "linux" else ("cmake-macos", "ninja-macos", "zlib", "zstd")
    urls = {p[0]: p[3] for p in pins if len(p) > 3 and p[3].startswith("http") and p[0] not in skip}
    with open(tree / "manifest.tsv", "w") as manifest:
        manifest.write(f"# {name}\n# file, SHA-256 (or -> the file a link names), origin, licence\n")
        for pin, url in urls.items():
            manifest.write(f"# {pin}: {url}\n")
        for line in lines:
            manifest.write("\t".join(line) + "\n")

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
    print(f"{archive.name}: {size} bytes, {raw} unpacked, {len(lines)} files\n{digest}")


main()
