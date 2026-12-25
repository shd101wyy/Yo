#!/usr/bin/env python3
"""Writes the reduced slice, which the compiler opens before it proves anything.

    python3 -I scripts/lean-slice/reduce.py <full.ndjson> <out.ndjson>

`<full.ndjson>` is what `export.sh` or `fetch.sh` writes. A proof term of
`src/verifier/lean/` meets the definitions it computes with and the statements of a few
theorems, and never the proof of one. So the reduced slice has every constant that such a
term reaches, each definition and inductive type whole, and each theorem as a statement
alone: an `axiom` record of the export format.

Nothing trusts this script. `tests/internal/verifier-lean-slice.test.yo` has the kernel
check the full slice and compares every constant of the reduced one with it, and the
compiler opens the file only when it has the sha256 in `src/verifier/lean/slice.yo`.
"""
import hashlib
import json
import pathlib
import re
import sys

# What a proof term names of Yo/Lia.lean; the types of these reach the rest.
ROOTS = ["Yo.Lia.prove", "Yo.Lia.dcons", "Yo.Lia.dnil", "Yo.Lia.pcons", "Yo.Lia.pnil"]
EMIT = pathlib.Path(__file__).resolve().parents[2] / "src/verifier/lean/emit.yo"
# The fields of a term that are terms.
PARTS = {"app": ("fn", "arg"), "forallE": ("type", "body"), "lam": ("type", "body"),
         "letE": ("type", "value", "body"), "proj": ("struct",)}
LITERALS = {"natVal": ["Nat"], "strVal": ["String", "String.ofList", "Char", "Char.ofNat", "List"]}


def members(kind, d):
    """The records of a declaration that have a name and a type."""
    return [x for part in ("types", "ctors", "recs") for x in d[part]] if kind == "inductive" else [d]


class Slice:
    def __init__(self, path):
        self.lines = [json.loads(line) for line in open(path, encoding="utf-8")]
        self.table = {"in": {}, "il": {}, "ie": {}}
        self.decls = {}  # by the id of each name it declares: the place in `lines`
        self.text = {0: ""}
        for at, r in enumerate(self.lines[1:], 1):
            key = next((k for k in self.table if k in r), None)
            if key is None:
                (kind, d), = r.items()
                for x in members(kind, d):
                    self.decls[x["name"]] = at
                continue
            self.table[key][r[key]] = r
            if key == "in":
                x = r.get("str") or r["num"]
                self.text[r["in"]] = ".".join(filter(None, [self.text[x["pre"]], str(x.get("str", x.get("i")))]))
        self.by_text = {t: n for n, t in self.text.items()}

    def reach(self, names):
        """The places of the declarations that `names` reach."""
        found, todo, seen = set(), [], set()

        def want(name):
            at = self.decls[name]
            if at not in found:
                found.add(at)
                todo.append(at)

        def term(e):
            stack = [e]
            while stack:
                e = stack.pop()
                if e in seen:
                    continue
                seen.add(e)
                for k, v in self.table["ie"][e].items():
                    if k == "const":
                        want(v["name"])
                    elif k == "proj":
                        want(v["typeName"])
                    for n in LITERALS.get(k, ()):
                        want(self.by_text[n])
                    stack.extend(v[f] for f in PARTS.get(k, ()))

        for n in names:
            want(self.by_text[n])
        while todo:
            (kind, d), = self.lines[todo.pop()].items()
            for x in members(kind, d):
                term(x["type"])
                for n in x.get("all", ()):
                    want(n)
                for rule in x.get("rules", ()):
                    term(rule["rhs"])
            if kind != "thm" and "value" in d:
                term(d["value"])
        # The kernel takes the four constants of `Quot` together.
        quot = {at for at in self.decls.values() if "quot" in self.lines[at]}
        return found | quot if found & quot else found


class Writer:
    """Writes records with their names, levels and terms numbered again, in the order of first use."""

    def __init__(self, src):
        self.src = src
        self.out = [src.lines[0]]
        self.ids = {"in": {0: 0}, "il": {0: 0}, "ie": {}}

    def _entry(self, key, old, change):
        ids = self.ids[key]
        if old not in ids:
            r = json.loads(json.dumps(self.src.table[key][old]))
            change(r)
            r[key] = ids[old] = len(ids)
            self.out.append(r)
        return ids[old]

    def name(self, n):
        def change(r):
            x = r.get("str") or r["num"]
            x["pre"] = self.name(x["pre"])
        return self._entry("in", n, change)

    def level(self, n):
        def change(r):
            if "succ" in r:
                r["succ"] = self.level(r["succ"])
            if "param" in r:
                r["param"] = self.name(r["param"])
            for k in ("max", "imax"):
                if k in r:
                    r[k] = [self.level(x) for x in r[k]]
        return self._entry("il", n, change)

    def term(self, n):
        def change(r):
            for k, v in r.items():
                for f in PARTS.get(k, ()):
                    v[f] = self.term(v[f])
                if k == "const":
                    v["us"] = [self.level(u) for u in v["us"]]
                if k == "sort":
                    r[k] = self.level(v)
                if k in ("const", "forallE", "lam", "letE"):
                    v["name"] = self.name(v["name"])
                if k == "proj":
                    v["typeName"] = self.name(v["typeName"])
        return self._entry("ie", n, change)

    def declaration(self, r):
        r = json.loads(json.dumps(r))
        (kind, d), = r.items()
        for x in members(kind, d):
            for k in ("name", "induct"):
                if k in x:
                    x[k] = self.name(x[k])
            for k in ("levelParams", "all", "ctors"):
                if k in x:
                    x[k] = [self.name(n) for n in x[k]]
            x["type"] = self.term(x["type"])
            for rule in x.get("rules", ()):
                rule["ctor"] = self.name(rule["ctor"])
                rule["rhs"] = self.term(rule["rhs"])
        if kind == "thm":
            r = {"axiom": {"isUnsafe": False, **{k: d[k] for k in ("levelParams", "name", "type")}}}
        elif "value" in d:
            d["value"] = self.term(d["value"])
        self.out.append(r)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.setrecursionlimit(100000)
    found = re.search(r"^CORE_NAMES :: \[(.*?)^\];", EMIT.read_text(encoding="utf-8"), re.M | re.S)
    src = Slice(sys.argv[1])
    places = sorted(src.reach(re.findall(r'"([^"]+)"', found[1]) + ROOTS))
    w = Writer(src)
    for at in places:
        w.declaration(src.lines[at])
    data = "".join(json.dumps(r, separators=(",", ":"), ensure_ascii=False) + "\n" for r in w.out).encode()
    pathlib.Path(sys.argv[2]).write_bytes(data)
    print(f"{sys.argv[2]}: {len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()}")
    stated = [src.text[src.lines[at]["thm"]["name"]] for at in places if "thm" in src.lines[at]]
    print("theorems stated without their proofs, for `STATED` of src/verifier/lean/slice.yo:")
    print(",\n".join(f'  "{n}"' for n in stated))


main()
