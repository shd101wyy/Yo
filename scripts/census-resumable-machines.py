#!/usr/bin/env python3
"""Hand-written resumable machines (plans/reference/COROUTINES.md §9, row 2).

A machine is a struct with a state tag and a step method: a field whose type is an enum
defined in the same file, and a method in an `impl` of the struct whose body both
`match`es on that field (`self.f`, `&self.f`, `self.f.*`) and assigns it (`self.f = …`),
so every resumption reads the phase and sets the next one. Found by shape, not by name.

Each machine is printed with its file and line, the tag field and enum, the step
methods, and its shape: `iterator` when a step method is `next` in an `impl` naming
`Iterator` (a generator's job, GENERATORS.md), else `push` (what C-4 could convert to a
`coro`). Struct and enum lines are counted as the twin's size.

Blind spots (audit #2215 finding 9.4): a count of zero is a lower bound. The detector
misses a phase kept in an integer, `bool` or `Option` field rather than an enum; an enum
imported from another module; dispatch by `cond((self.state == …) => …)` instead of
`match`; and a machine whose step method reads the phase while a helper method advances
it (the read and the write are not in one method).

Usage: python3 scripts/census-resumable-machines.py <dir> [<dir> ...]
  (the plan's census: std and the example repositories)
"""
import os
import re
import sys


def matching(s, i):
    depth = 0
    for j in range(i, len(s)):
        if s[j] == "(":
            depth += 1
        elif s[j] == ")":
            depth -= 1
            if depth == 0:
                return j + 1
    return len(s)


def top_split(s):
    out, depth, cur = [], 0, ""
    for c in s:
        if c == "," and depth == 0:
            out.append(cur)
            cur = ""
            continue
        depth += {"(": 1, ")": -1}.get(c, 0)
        cur += c
    out.append(cur)
    return [x.strip() for x in out if x.strip()]


COMMENT = re.compile(r"//[^\n]*")


def forms(src, keyword):
    """(name, start offset, text) of each top-level `Name :: keyword(…)`, also through a
    generic constructor `Name :: (fn(T : Type) -> Type)(keyword(…))`."""
    out = []
    for m in re.finditer(r"^([A-Z]\w*) :: ", src, re.M):
        i = m.end()
        if src.startswith("(fn(", i):
            j = matching(src, i)
            k = re.match(r"\(\s*", src[j:])
            if not k:
                continue
            i = j + k.end()
        if src.startswith(keyword + "(", i):
            o = i + len(keyword)
            out.append((m.group(1), m.start(), src[o + 1:matching(src, o) - 1]))
    return out


def impls(src, name):
    """Member texts of every `impl(…, <name>, …)` and whether it names `Iterator`."""
    out = []
    for m in re.finditer(r"^impl\(", src, re.M):
        body = src[m.end():matching(src, m.end() - 1) - 1]
        parts = top_split(body)
        target = next((p for p in parts if not re.match(r"(generic|where)\(", p)), "")
        if not re.fullmatch(name + r"(\(.*\))?", target, re.S):
            continue
        iterator = bool(re.search(r"\bIterator\(", body))
        for mm in re.finditer(r"^\s*([a-z_]\w*) :\s*\(?\s*\(?fn\(", body, re.M):
            start = mm.start()
            nxt = re.search(r"^\s{0,4}[a-z_]\w* :\s*\(?\s*\(?fn\(", body[mm.end():], re.M)
            end = mm.end() + nxt.start() if nxt else len(body)
            out.append((mm.group(1), body[start:end], iterator))
    return out


def census(path):
    src = COMMENT.sub("", open(path, errors="replace").read())
    enums = {n for n, _, _ in forms(src, "enum")}
    found = []
    for name, off, body in forms(src, "struct"):
        tags = []
        for field in top_split(body):
            fm = re.match(r"(?:mut\()?([a-z_]\w*)\)? : ([A-Z]\w*)", field)
            if fm and fm.group(2) in enums and fm.group(2) not in ("Option", "Result"):
                tags.append((fm.group(1), fm.group(2)))
        if not tags:
            continue
        for f, enum in tags:
            steps, iterator = [], False
            for meth, text, is_iter in impls(src, name):
                reads = re.search(r"match\(\s*&?self\." + f + r"\b", text)
                writes = re.search(r"\bself\." + f + r" = ", text)
                if reads and writes:
                    steps.append(meth)
                    iterator = iterator or (is_iter and meth == "next")
            if steps:
                line = src.count("\n", 0, off) + 1
                found.append((line, name, f, enum, steps, "iterator" if iterator else "push"))
    return found


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    total = {"iterator": 0, "push": 0}
    for root in sys.argv[1:]:
        n = 0
        for d, _, fs in sorted(os.walk(root)):
            if "/." in d or "/yo-out" in d or "/node_modules" in d:
                continue
            for f in sorted(fs):
                if not f.endswith(".yo"):
                    continue
                p = os.path.join(d, f)
                for line, name, field, enum, steps, shape in census(p):
                    print(f"{os.path.relpath(p, root)}:{line}\t{name}.{field} : {enum}\tsteps {','.join(steps)}\t{shape}")
                    total[shape] += 1
                    n += 1
        print(f"# {root}: {n} machine(s)")
    print(f"census\tpush\t{total['push']}\titerator\t{total['iterator']}")


if __name__ == "__main__":
    main()
