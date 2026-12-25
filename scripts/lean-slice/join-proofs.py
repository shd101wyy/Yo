#!/usr/bin/env python3
"""Puts the theorems of `yo check --report --proofs-to <part>` behind a full export.

  join-proofs.py <full export> <part> <out>

<part> numbers its names, levels and terms as a file of its own would. Here they
get the numbers after those of the full export, so that <out> is one export that a
checker of Lean's format reads (PROOF_KERNEL section 11.6, N5). This script is not
trusted: a number it got wrong names another term, and the checker then refuses the
theorem or reads a proposition that is written in <out> for anyone to see.
"""
import json
import sys


def last_numbers(path):
    names = levels = 1  # the anonymous name and the level zero have no record
    terms = 0
    with open(path, encoding="utf-8") as f:
        for line in f:
            r = json.loads(line)
            if "in" in r:
                names = r["in"] + 1
            elif "il" in r:
                levels = r["il"] + 1
            elif "ie" in r:
                terms = r["ie"] + 1
    return names, levels, terms


def main(full, part, out):
    names, levels, terms = last_numbers(full)

    def name(i):
        return i if i == 0 else i - 1 + names

    def level(i):
        return i if i == 0 else i - 1 + levels

    def term(i):
        return i + terms

    def moved(r):
        if "in" in r:
            kind = "str" if "str" in r else "num"
            return {"in": name(r["in"]), kind: {**r[kind], "pre": name(r[kind]["pre"])}}
        if "il" in r:
            (kind,) = set(r) - {"il"}
            v = r[kind]
            v = name(v) if kind == "param" else [level(x) for x in v] if isinstance(v, list) else level(v)
            return {"il": level(r["il"]), kind: v}
        if "thm" in r:
            t = r["thm"]
            return {"thm": {"all": [name(x) for x in t["all"]], "levelParams": t["levelParams"],
                            "name": name(t["name"]), "type": term(t["type"]), "value": term(t["value"])}}
        (kind,) = set(r) - {"ie"}
        v = r[kind]
        if kind == "sort":
            v = level(v)
        elif kind == "const":
            v = {"name": name(v["name"]), "us": [level(x) for x in v["us"]]}
        elif isinstance(v, dict):
            v = {k: name(x) if k in ("name", "typeName") else term(x)
                 if k in ("fn", "arg", "type", "body", "value", "struct") else x for k, x in v.items()}
        return {"ie": term(r["ie"]), kind: v}

    count = 0
    with open(out, "w", encoding="utf-8") as o:
        with open(full, encoding="utf-8") as f:
            for line in f:
                o.write(line)
        with open(part, encoding="utf-8") as f:
            for line in f:
                if line.strip():
                    r = moved(json.loads(line))
                    count += "thm" in r
                    o.write(json.dumps(r, separators=(",", ":"), ensure_ascii=False) + "\n")
    if count == 0:
        sys.exit("join-proofs: the part has no theorem, so there is nothing to check")
    print(f"{out}: {count} theorems behind {full}")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
