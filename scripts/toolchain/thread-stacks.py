#!/usr/bin/env python3
"""Gives the threads of a Linux `yo-cc` 8 MiB of stack, in an archive that is published already.

  python3 -I scripts/toolchain/thread-stacks.py <archive.tar.xz> <its SHA-256> <new id> <output dir>
  python3 -I scripts/toolchain/thread-stacks.py --check <yo-cc>

musl takes the stack of a thread that asks for no size from the executable: the size in memory of the program header
PT_GNU_STACK, 128 KiB when it is 0 and never more than 8 MiB. lld optimizes ThinLTO's units in such threads, and there
LLVM needs more than 128 KiB for a loop of 130 chained steps
(issues/fixed/2027-01-02-the-bundled-linker-dies-on-a-long-loop.md).

The linker writes that field for `-z stack-size`, which build-yo-cc.sh passes since. This writes the same 8 bytes into the
executable of an archive, and the new id and the executable's new hash into manifest.tsv. Everything else is what was
published, in the same order, packed as assemble.py packs. `--check` stops when an executable has another value.
"""
import hashlib
import io
import lzma
import struct
import sys
import tarfile
from pathlib import Path

STACK = 8 << 20
PT_GNU_STACK = 0x6474E551


def field(elf):
    """Where the 8 bytes are in a 64-bit little-endian ELF file."""
    if elf[:6] != b"\x7fELF\x02\x01":
        raise SystemExit("yo-cc is not a 64-bit little-endian ELF file")
    at, size, count = struct.unpack_from("<Q", elf, 32)[0], *struct.unpack_from("<HH", elf, 54)
    found = [at + i * size + 40 for i in range(count) if struct.unpack_from("<I", elf, at + i * size)[0] == PT_GNU_STACK]
    if len(found) != 1:
        raise SystemExit(f"yo-cc has {len(found)} headers PT_GNU_STACK")
    return found[0]


def main():
    if sys.argv[1] == "--check":
        elf = Path(sys.argv[2]).read_bytes()
        size = struct.unpack_from("<Q", elf, field(elf))[0]
        if size != STACK:
            raise SystemExit(f"{sys.argv[2]}: a thread gets {size or 128 << 10} bytes of stack, not {STACK}")
        print(f"ok: a thread of yo-cc gets {STACK} bytes of stack")
        return
    archive, pin, ident, out = Path(sys.argv[1]), sys.argv[2], sys.argv[3], Path(sys.argv[4])
    packed = archive.read_bytes()
    if hashlib.sha256(packed).hexdigest() != pin:
        raise SystemExit(f"{archive} is not the file with the SHA-256 {pin}")
    old = tarfile.open(fileobj=io.BytesIO(lzma.decompress(packed)))
    was = old.getmembers()[0].name
    triple = was.removeprefix("yo-toolchain-").split("-", 2)[2]
    name = f"yo-toolchain-{ident}-{triple}"
    elf = old.extractfile(f"{was}/bin/yo-cc").read()
    at = field(elf)
    if struct.unpack_from("<Q", elf, at)[0] != 0:
        raise SystemExit("yo-cc has a stack size already")
    new = {"bin/yo-cc": elf[:at] + struct.pack("<Q", STACK) + elf[at + 8 :]}
    manifest = old.extractfile(f"{was}/manifest.tsv").read()
    for a, b in ((f"# {was}\n", f"# {name}\n"), *((f"bin/yo-cc\t{hashlib.sha256(e).hexdigest()}\t", f"bin/yo-cc\t{hashlib.sha256(new['bin/yo-cc']).hexdigest()}\t") for e in [elf])):
        if manifest.count(a.encode()) != 1:
            raise SystemExit(f"manifest.tsv has no single {a!r}")
        manifest = manifest.replace(a.encode(), b.encode())
    new["manifest.tsv"] = manifest

    out.mkdir(parents=True, exist_ok=True)
    target = out / f"{name}.tar.xz"
    with lzma.open(target, "wb", preset=9 | lzma.PRESET_EXTREME) as xz:
        with tarfile.open(fileobj=xz, mode="w|", format=tarfile.USTAR_FORMAT) as tar:
            for info in old.getmembers():
                path = info.name.removeprefix(was).removeprefix("/")
                data = (new.get(path) or old.extractfile(info).read()) if info.isreg() else None
                info.name = f"{name}/{path}" if path else name
                info.size = len(data) if data is not None else 0
                tar.addfile(info, io.BytesIO(data) if data is not None else None)

    # Read back: what differs from the published archive is the executable's 8 bytes and two lines of the manifest.
    made = tarfile.open(target)
    old = tarfile.open(fileobj=io.BytesIO(lzma.decompress(packed)))
    count = 0
    for a, b in zip(old, made, strict=True):
        path = a.name.removeprefix(was)
        same = ("mode", "uid", "gid", "uname", "gname", "mtime", "type", "linkname", "size")
        if b.name != name + path or any(getattr(a, k) != getattr(b, k) for k in same):
            raise SystemExit(f"{b.name} is not as it was")
        if a.isreg():
            count += 1
            before, after = old.extractfile(a).read(), made.extractfile(b).read()
            if path == "/bin/yo-cc":
                before, after = before[:at] + before[at + 8 :], after[:at] + after[at + 8 :]
            elif path == "/manifest.tsv":
                before, after = ([x for i, x in enumerate(m.split(b"\n")) if i and not x.startswith(b"bin/yo-cc\t")] for m in (before, after))
            if before != after:
                raise SystemExit(f"{b.name} is not as it was")
    data = target.read_bytes()
    print(f"{target.name}: {count} files, all as published but 8 bytes of bin/yo-cc and two lines of manifest.tsv")
    print(f"host {triple} {hashlib.sha256(data).hexdigest()} {len(data)}")


main()
