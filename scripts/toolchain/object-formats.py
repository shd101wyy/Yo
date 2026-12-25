"""Says what each file is, from its bytes: ELF, PE, WebAssembly or Mach-O, its machine, and whether a Mach-O file
carries a code signature. Used by .github/workflows/toolchain.yml on the files prove-yo-cc.sh links.

    python3 -I scripts/toolchain/object-formats.py <file>...

Exits 1 for a file it does not know, and for a linked arm64 Mach-O file with no signature: macOS refuses to run one."""

import struct
import sys


def describe(b):
    if b[:4] == b"\x7fELF":
        return "ELF machine %d" % struct.unpack_from("<H", b, 18)
    if b[:4] == b"\0asm":
        return "WebAssembly"
    if b[:2] == b"MZ":
        pe = struct.unpack_from("<I", b, 60)[0]
        return "PE machine 0x%x" % struct.unpack_from("<H", b, pe + 4)
    if b[:4] == b"\xcf\xfa\xed\xfe":
        cpu, _, filetype, ncmds = struct.unpack_from("<IIII", b, 4)
        commands, at = [], 32
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<II", b, at)
            commands.append(cmd)
            at += size
        signed = 0x1D in commands
        if filetype == 2 and not signed:
            return None
        return "Mach-O cpu 0x%x, filetype %d, %s" % (cpu, filetype, "signed" if signed else "not signed")
    if struct.unpack_from("<H", b)[0] in (0x8664, 0xAA64):
        return "COFF object 0x%x" % struct.unpack_from("<H", b)
    return None


bad = 0
for path in sys.argv[1:]:
    with open(path, "rb") as f:
        what = describe(f.read())
    print("format: %s: %s" % (path.rsplit("/", 1)[-1], what or "WRONG"))
    bad |= what is None
sys.exit(bad)
