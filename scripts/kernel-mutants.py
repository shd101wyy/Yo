#!/usr/bin/env python3
"""Altered exports that `yo kernel check` must not accept (PROOF_KERNEL K2).

The Lean Kernel Arena's invalid proofs are the errors that people thought of. This
script makes others from its valid exports, three kinds, each with an answer that
is known without another checker:

  derived  a number, a list, a rule, a name or a type in an inductive block, which
           the kernel derives itself, is changed: never accepted.
  fresh    `axiom P : Prop` is added, and a theorem of type `P` whose value is made
           at random from the terms of the file and `P`: never accepted.
  any      any number anywhere is changed. The result may be valid, so only the
           lack of a verdict is an error: a crash or a timeout.

    python3 -I scripts/kernel-mutants.py --bin <yo> [--suite <tarball>] [--seed N] [--count N]
                                         [--jobs N] [--only REGEX] [--keep DIR]

The suite is `kernel-arena.py`'s pinned one. A seed gives the same mutants again.
`--count` is the number per kind and export. `--keep` keeps the exports that the
kernel got wrong. Exit codes: 0 none, 1 some, 3 not the pinned suite.
"""
import argparse
import collections
import concurrent.futures
import copy
import importlib.util
import json
import os
import random
import re
import subprocess
import sys
import tarfile
import tempfile

MAX_BYTES = 300_000  # a larger export says nothing more, only later
TIMEOUT = 600  # the slowest unaltered export takes 40 to 130 s, depending on the load
FLAGS = {"isImpredicative", "isK", "hasLargeElim", "hasProjections", "hasEta"}  # an exporter's choice, within the rules
VERDICTS = {0: "accepted", 1: "refused", 2: "not judged", 3: "accepted in part"}


def derived_sites(block):
    """The places in an inductive block that follow from its declaration."""
    out = []

    def walk(o, path):
        for k, v in (o.items() if isinstance(o, dict) else enumerate(o)):
            p = path + (k,)
            if isinstance(v, (dict, list)):
                if isinstance(v, list) and v and k != "types":
                    out.append((p, "list"))
                walk(v, p)
            elif isinstance(v, bool):
                if k not in FLAGS:
                    out.append((p, "bool"))
            elif path and path[-1] in ("all", "ctors") or k in ("induct", "ctor"):
                out.append((p, "name"))
            elif k in ("type", "rhs"):
                out.append((p, "term"))
            elif k in ("cidx", "nfields") or str(k).startswith("num"):
                out.append((p, "number"))

    walk({k: v for k, v in block.items() if k != "types"}, ())
    # A type or a constructor's type is the declaration itself: another one may be valid. Its counts are not.
    walk({"types": [{k: v for k, v in t.items() if k != "type"} for t in block["types"]]}, ())
    return [(p, kind) for p, kind in out if not (kind == "term" and p[0] == "ctors")]


def at(o, path):
    for k in path:
        o = o[k]
    return o


def numbers(o, path=()):
    if isinstance(o, (dict, list)):
        for k, v in (o.items() if isinstance(o, dict) else enumerate(o)):
            yield from numbers(v, path + (k,))
    elif isinstance(o, int) and not isinstance(o, bool):
        yield path


def change(rnd, v, kind, terms, names):
    if kind == "bool":
        return not v
    if kind == "number":
        return max(0, v + rnd.choice((-1, 1, 1, 2)))
    if kind in ("term", "name"):
        return rnd.randrange(terms if kind == "term" else names)
    v = list(v)
    how = rnd.choice(("drop", "double", "swap"))
    if how == "drop":
        v.pop(rnd.randrange(len(v)))
    elif how == "double":
        v.append(copy.deepcopy(rnd.choice(v)))
    elif len(v) > 1:
        a, b = rnd.sample(range(len(v)), 2)
        v[a], v[b] = v[b], v[a]
    return v


def fresh(rnd, recs, terms, names):
    """Records that add `P` and a theorem of `P` with a value made at random."""
    p, ie = terms + 1, terms + 2
    out = [{"in": names, "str": {"pre": 0, "str": "P#"}}, {"in": names + 1, "str": {"pre": 0, "str": "t#"}},
           {"ie": terms, "sort": 0}, {"axiom": {"name": names, "levelParams": [], "type": terms, "isUnsafe": False}},
           {"ie": p, "const": {"name": names, "us": []}}]
    thms = [r["thm"] for r in recs if "thm" in r]
    if thms and rnd.random() < 0.3:
        t = rnd.choice(thms)
        value, params = t["value"], t["levelParams"]
    else:
        value, params = rnd.randrange(terms), (rnd.choice(thms)["levelParams"] if thms else [])
    for _ in range(rnd.randrange(4)):
        arg = rnd.choice((p, value, rnd.randrange(terms), rnd.randrange(terms)))
        node = rnd.choice(("app", "app", "app", "lam", "letE"))
        if node == "app":
            out.append({"ie": ie, "app": {"fn": value, "arg": arg}})
        elif node == "lam":
            out.append({"ie": ie, "lam": {"name": 0, "type": arg, "body": value, "binderInfo": "default"}})
        else:
            out.append({"ie": ie, "letE": {"name": 0, "type": p, "value": arg, "body": value, "nondep": False}})
        value, ie = ie, ie + 1
    return out + [{"thm": {"name": names + 1, "levelParams": params, "type": p, "value": value, "all": [names + 1]}}]


def mutants(rnd, name, lines, count):
    recs = [json.loads(line) for line in lines]
    terms = 1 + max((r["ie"] for r in recs if "ie" in r), default=0)
    names = 1 + max((r["in"] for r in recs if "in" in r), default=0)

    def replaced(i, path, v):
        r = copy.deepcopy(recs[i])
        at(r, path[:-1])[path[-1]] = v
        return lines[:i] + [json.dumps(r)] + lines[i + 1:]

    sites = [(i, ("inductive",) + p, kind) for i, r in enumerate(recs)
             if "inductive" in r and not r["inductive"]["types"][0]["isUnsafe"] for p, kind in derived_sites(r["inductive"])]
    for i, path, kind in rnd.sample(sites, min(count, len(sites))):
        old = at(recs[i], path)
        new = change(rnd, old, kind, terms, names)
        if new != old:
            yield name, "derived", f"line {i + 1}, {'/'.join(map(str, path))}: {old} -> {new}", replaced(i, path, new)
    for _ in range(count):
        tail = [json.dumps(r) for r in fresh(rnd, recs, terms, names)]
        yield name, "fresh", " ".join(tail[5:]), lines + tail
    for _ in range(count):
        i = rnd.randrange(len(recs))
        places = list(numbers(recs[i]))
        if places:
            path = rnd.choice(places)
            old = at(recs[i], path)
            new = rnd.choice((0, old + 1, max(0, old - 1), rnd.randrange(terms), rnd.randrange(terms), 2**32 - 1, 2**64))
            yield name, "any", f"line {i + 1}, {'/'.join(map(str, path))}: {old} -> {new}", replaced(i, path, new)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True)
    ap.add_argument("--suite")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--count", type=int, default=5)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--only")
    ap.add_argument("--keep")
    a = ap.parse_args()
    a.upstream = False
    binary = os.path.abspath(a.bin)
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("kernel_arena", os.path.join(os.path.dirname(os.path.abspath(__file__)), "kernel-arena.py"))
    arena = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(arena)
    data = arena.load(a)
    with tempfile.TemporaryDirectory(prefix="yo-kernel-mutants-") as root:
        archive, suite = os.path.join(root, "suite.tar.gz"), os.path.join(root, "suite")
        with open(archive, "wb") as f:
            f.write(data)
        with tarfile.open(archive) as t:
            t.extractall(suite, filter="data")

        def cases():
            for d, dirs, fs in os.walk(os.path.join(suite, "good")):
                dirs.sort()
                for name in sorted(fs):
                    path = os.path.join(d, name)
                    rel = os.path.relpath(path, suite)
                    if os.path.getsize(path) > MAX_BYTES or (a.only and not re.search(a.only, rel)):
                        continue
                    try:
                        with open(path, encoding="utf-8") as f:
                            lines = f.read().splitlines()
                        found = list(mutants(random.Random(f"{a.seed} {rel}"), rel, lines, a.count))
                    except ValueError:  # an export whose point is a string that JSON or UTF-8 does not allow
                        continue
                    yield from found

        def judge(job):
            n, (name, kind, what, lines) = job
            path = os.path.join(root, f"{n}.ndjson")
            with open(path, "w", encoding="utf-8") as f:
                f.write("\n".join(lines) + "\n")
            try:
                p = subprocess.run([binary, "kernel", "check", path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   timeout=TIMEOUT, check=False)
                text = p.stdout.decode("utf-8", "replace").replace(path, "").replace("\n", " | ")
                verdict = VERDICTS.get(p.returncode, "")
                if not verdict or not text.startswith(verdict + ":"):
                    verdict = f"no verdict (exit code {p.returncode})"
            except subprocess.TimeoutExpired:
                verdict, text = "timeout", ""
            wrong = verdict not in VERDICTS.values() or (verdict.startswith("accepted") and kind != "any")
            if wrong and a.keep:
                os.makedirs(a.keep, exist_ok=True)
                os.replace(path, os.path.join(a.keep, f"{a.seed}-{n}.ndjson"))
            else:
                os.unlink(path)
            return n, name, kind, what, verdict, text, wrong

        count, bad = collections.Counter(), 0
        with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
            for n, name, kind, what, verdict, text, wrong in pool.map(judge, enumerate(cases())):
                count[kind, verdict] += 1
                if wrong:
                    bad += 1
                    print(f"{verdict}: mutant {n} of {name}, {kind}: {what[:300]} {text[:300]}", flush=True)
    for (kind, verdict), k in sorted(count.items()):
        print(f"{kind}: {k} {verdict}")
    print(f"seed {a.seed}: {sum(count.values())} mutants, {bad} wrong")
    return 1 if bad or not count else 0


if __name__ == "__main__":
    sys.exit(main())
