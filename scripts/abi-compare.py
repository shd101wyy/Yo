#!/usr/bin/env python3
"""Compare lowered C signatures: ours against clang's.

  abi-compare.py [--arm64] <ours.ll> <clang.ll>

Both files are LLVM text. Every function `ours.ll` declares is looked up in
`clang.ll`, declared or defined there, and the two must agree on

  - the types of the result and of each parameter. A type is read as the list
    of its scalars, because `[2 x float]`, `{ float, float }` and a named struct
    of the two are one result to a target;
  - `zeroext`, `signext`, `byval`, `sret` with their size and alignment, and
    `alignstack`. Any other attribute is a hint to the optimizer.

--arm64: clang may write ptr where ours has i64, in a parameter. A clang newer
than 18 does so for a struct of pointers, which takes the same registers. A
pointer to a copy looks the same, so an older clang is the stricter judge.

Exits 1 when a signature differs or clang has no such function.
"""
import re
import sys

ATTRS = ("zeroext", "signext")
TOKEN = re.compile(r'%"(?:[^"\\]|\\.)*"|[%@][\w.$-]+|@"[^"]*"|\.\.\.|<\{|\}>|[\[\]{}()<>,*]|[^\s\[\]{}()<>,]+')
SCALARS = {"half": 2, "float": 4, "double": 8, "ptr": 8, "x86_fp80": 16, "fp128": 16}


def parse_type(toks, i):
    """The type at toks[i] as a tree, and the index after it."""
    t = toks[i]
    if t == "[" or t == "<":
        inner, j = parse_type(toks, i + 3)
        return (("array" if t == "[" else "vector"), int(toks[i + 1]), inner), j + 1
    if t == "{" or t == "<{":
        fields, i = [], i + 1
        while toks[i] not in ("}", "}>"):
            if toks[i] == ",":
                i += 1
                continue
            f, i = parse_type(toks, i)
            fields.append(f)
        return ("packed" if t == "<{" else "struct", fields), i + 1
    return t, i + 1


class Module:
    def __init__(self, path):
        self.types, self.functions = {}, {}
        self.pointer, self.quad_align = 8, 16
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                if line.startswith("%") and " = type " in line:
                    name, body = line.split(" = type ", 1)
                    if not body.startswith("opaque"):
                        self.types[name.strip()] = parse_type(TOKEN.findall(body), 0)[0]
                elif line.startswith("target datalayout"):
                    # wasm32 has 4-byte pointers, Emscripten 8-aligned quads.
                    rules = line.split('"')[1].split("-")
                    self.pointer = 4 if "p:32:32" in rules else 8
                    self.quad_align = 8 if "f128:64" in rules else 16
                elif line.startswith(("declare ", "define ")):
                    self.function(line)

    def layout(self, t):
        if isinstance(t, str):
            if t.startswith("%"):
                return self.layout(self.types[t])
            if t in ("ptr", "fp128"):
                return (self.pointer, self.pointer) if t == "ptr" else (16, self.quad_align)
            size = SCALARS.get(t) or (int(t[1:]) + 7) // 8
            align = 1
            while align < size:
                align *= 2
            return (size + align - 1) // align * align, align
        if t[0] in ("array", "vector"):
            size, align = self.layout(t[2])
            return size * t[1], size * t[1] if t[0] == "vector" else align
        end, most = 0, 1
        for f in t[1]:
            size, align = self.layout(f)
            align = 1 if t[0] == "packed" else align
            end = (end + align - 1) // align * align + size
            most = max(most, align)
        return (end + most - 1) // most * most, most

    def leaves(self, t):
        if isinstance(t, str):
            return self.leaves(self.types[t]) if t.startswith("%") else [t]
        if t[0] == "vector":
            return [f"<{t[1]} x {t[2]}>"]
        if t[0] == "array":
            return self.leaves(t[2]) * t[1]
        return [leaf for f in t[1] for leaf in self.leaves(f)]

    def slot(self, toks, i, stop):
        """A result or a parameter: its attributes and its type, in either order."""
        attrs, ty = [], None
        while toks[i] not in stop:
            t = toks[i]
            if t in ATTRS:
                attrs.append(t)
                i += 1
            elif t in ("sret", "byval") and toks[i + 1] == "(":
                of, i = parse_type(toks, i + 2)
                attrs.append(f"{t}({self.layout(of)[0]})")
                i += 1
            elif t == "alignstack":
                attrs.append(f"{t}({toks[i + 2]})")
                i += 4
            elif t == "align" and any(a.startswith(("sret", "byval")) for a in attrs):
                attrs.append(f"align {toks[i + 1]}")
                i += 2
            elif ty is None and (t in "[<{<{" or t == "void" or t in SCALARS or t == "..." or re.fullmatch(r"i\d+", t) or t in self.types):
                ty, i = parse_type(toks, i)
            elif i + 1 < len(toks) and toks[i + 1] == "(" and not t.startswith("@"):
                depth, i = 1, i + 2
                while depth:
                    depth += {"(": 1, ")": -1}.get(toks[i], 0)
                    i += 1
            else:
                i += 1
        leaves = [] if ty in ("void", None) else self.leaves(ty)
        return (tuple(leaves), tuple(attrs)), i

    def function(self, line):
        toks = TOKEN.findall(line)
        at = next(i for i, t in enumerate(toks) if t.startswith("@"))
        result, _ = self.slot(toks[:at] + ["@"], 1, ("@",))
        params, i = [], at + 2
        while toks[i] != ")":
            p, i = self.slot(toks, i, (",", ")"))
            params.append(p)
            if toks[i] == ",":
                i += 1
        self.functions[toks[at][1:].strip('"')] = (result, tuple(params), line.strip())


def main():
    args = [a for a in sys.argv[1:] if a != "--arm64"]
    arm64 = "--arm64" in sys.argv
    ours, clang = Module(args[0]), Module(args[1])

    def same(mine, theirs):
        if theirs is None or mine[0] != theirs[0] or len(mine[1]) != len(theirs[1]):
            return False
        for (a, a_attrs), (b, b_attrs) in zip(mine[1], theirs[1]):
            if arm64 and set(a) == {"i64"} and set(b) == {"ptr"}:
                b = ("i64",) * len(b)
            if (a, a_attrs) != (b, b_attrs):
                return False
        return True

    wrong = 0
    for name, mine in ours.functions.items():
        theirs = clang.functions.get(name)
        if same(mine, theirs):
            continue
        wrong += 1
        if wrong <= 20:
            print(f"  ours   {mine[2]}\n  clang  {theirs[2] if theirs else 'no such function'}")
    print(f"  {len(ours.functions)} signatures, {wrong} differ")
    return 1 if wrong or not ours.functions else 0


if __name__ == "__main__":
    sys.exit(main())
