#!/usr/bin/env python3
"""Makes glibc's stubs: shared objects that hold the names, versions and sizes glibc exports, and no code
(plans/backlog/BUNDLED_TOOLCHAIN.md §5.2). A program is linked against them and loads the machine's glibc when it runs.

  python3 -I glibc-stubs.py <dir with one `readelf --dyn-syms -W` output per soname> <output dir>

Writes <soname>.S and <soname>.map; build-sysroots.sh links them.
"""
import re
import sys
from pathlib import Path

LINE = re.compile(
    r"^\s*\d+:\s+([0-9a-f]+)\s+(0x[0-9a-f]+|\d+)\s+(\w+)\s+(\w+)\s+\w+(?:\s+\[[^\]]*\])?\s+(\S+)\s+([^@\s]+)(@@?)(\S+)"
)


def version_key(v):
    return [int(n) for n in re.findall(r"\d+", v)]


def symbols(text):
    for line in text.splitlines():
        m = LINE.match(line)
        if not m:
            continue
        value, size, kind, bind, ndx, name, at, version = m.groups()
        # A name that glibc itself imports, a version's own symbol, and what only glibc's parts may use.
        if ndx in ("UND", "ABS") or version == "GLIBC_PRIVATE":
            continue
        yield int(value, 16), int(size, 0), kind, bind, name, at, version


def stub(text):
    # Names of one address stay names of one address: a program that copies `environ` into itself must take over
    # `__environ` with it, and the linker sees that they are one object by their address alone.
    objects = {}
    functions = {}
    for value, size, kind, bind, name, at, version in symbols(text):
        if kind == "TLS":
            raise SystemExit(f"a public thread-local symbol, which the stubs do not write: {name}")
        group = objects if kind == "OBJECT" else functions
        group.setdefault(value, []).append((size, bind, name, at, version))
    out = ['.section .note.GNU-stack,"",%progbits']
    versions = set()
    n = 0
    for section, kind, groups in ((".text", "%function", functions), (".bss", "%object", objects)):
        out.append(section)
        for value in sorted(groups):
            if groups is objects:
                out.append(f".balign {min(64, value & -value) if value else 64}")
            for size, bind, name, at, version in sorted(groups[value], key=lambda s: s[2:]):
                versions.add(version)
                label = f"__yo_stub_{n}"
                n += 1
                out.append(f".{'weak' if bind == 'WEAK' else 'globl'} {label}")
                out.append(f".type {label}, {kind}")
                out.append(f".size {label}, {size if groups is objects else 4}")
                out.append(f".symver {label}, {name}{at}{version}")
                out.append(f"{label}:")
            out.append(f".skip {max(4, max(s[0] for s in groups[value])) if groups is objects else 4}")
    script = []
    previous = ""
    for v in sorted(versions, key=version_key):
        script.append(f"{v} {{{' local: *;' if not previous else ''} }}{previous};")
        previous = f" {v}"
    return "\n".join(out) + "\n", "\n".join(script) + "\n"


def main():
    source, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for listing in sorted(source.iterdir()):
        asm, script = stub(listing.read_text())
        (out / f"{listing.name}.S").write_text(asm)
        (out / f"{listing.name}.map").write_text(script)
        print(f"{listing.name}: {asm.count('.symver')} symbols, {script.count(';') - 1} versions")


main()
