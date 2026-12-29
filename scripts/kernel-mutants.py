#!/usr/bin/env python3
"""Altered exports that `yo kernel check` must not accept (PROOF_KERNEL K2).

The Lean Kernel Arena's invalid proofs are the errors that people thought of. This
script makes others from its valid exports, three kinds, each with an answer that
is known without another checker:

  derived  a number, a list, a rule, a name or a type in an inductive block, which
           the kernel derives itself, is changed: never accepted. The order of a block's
           recursors is no such place (`says_the_same`).
  fresh    `axiom P : Prop` is added, and a theorem of type `P` whose value is made
           at random from the terms of the file and `P`: never accepted.
  any      any number anywhere is changed. The result may be valid, so only the
           lack of a verdict is an error: a crash or a timeout. A timeout under
           `good/perf/` is printed and counted, and is no error (`is_wrong`).

    python3 -I scripts/kernel-mutants.py --bin <yo> [--suite <tarball>] [--seed N] [--count N]
                                         [--jobs N] [--only REGEX] [--keep DIR]
    python3 -I scripts/kernel-mutants.py --self-test    # no kernel and no suite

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
import shutil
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


def says_the_same(path, old, new):
    """Whether `new` in the place of `old` leaves an export that says the same.

    The recursors of a block have no order. lean4export writes them by the hashes of their names
    (`NameSet`), so valid exports have them in any order; Lean's kernel never reads them, and Lean's
    replay compares each with the derived one of its name, as this kernel does.
    """
    if path == ("inductive", "recs"):
        old, new = (sorted(json.dumps(r, sort_keys=True) for r in v) for v in (old, new))
    return old == new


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
        if not says_the_same(path, old, new):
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


def is_wrong(name, kind, verdict):
    """Whether `verdict` is an error for a mutant of the export `name`.

    The exports of `perf/` are quick only by the kernel's short cuts, and any changed number may turn one off:
    without the name `Nat.add` a sum is made by unfolding a definition, and the right verdict of one mutant took
    16 minutes and 17 GB. The kernel's own limits come later than that. So a timeout there is no sign of a hang.
    """
    if verdict == "timeout" and kind == "any" and "/perf/" in name:
        return False
    return verdict not in VERDICTS.values() or (verdict.startswith("accepted") and kind != "any")


def self_test():
    """Of a block with two recursors, no mutant only reorders them, and the other mutants are still made."""
    case = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tests/cli-cases/kernel-check-block-as-derived")
    with open(os.path.join(case, "fixture/block-ok.ndjson"), encoding="utf-8") as f:
        lines = f.read().splitlines()
    i = next(i for i, line in enumerate(lines) if '"inductive"' in line and len(json.loads(line)["inductive"]["recs"]) == 2)

    def parts(line):
        return {k: [json.dumps(r) for r in v] for k, v in json.loads(line)["inductive"].items()}

    good, made = parts(lines[i]), collections.Counter()
    for seed in range(300):
        for _, kind, _, new in mutants(random.Random(seed), "block-ok", lines, 5):
            if kind == "derived" and new[i] != lines[i]:
                for k, v in parts(new[i]).items():
                    if v != good[k]:
                        made[k, "order" if sorted(v) == sorted(good[k]) else "number" if len(v) != len(good[k]) else "content"] += 1
    missing = {(k, what) for k in ("ctors", "recs") for what in ("order", "number", "content")} - set(made)
    if missing != {("recs", "order")}:
        print(f"self-test failed: made {dict(made)}", file=sys.stderr)
        return 1
    for name, kind, verdict, want in (
            ("good/perf/x", "any", "timeout", False), ("good/other/x", "any", "timeout", True), ("good/perf/x", "fresh", "timeout", True),
            ("good/perf/x", "any", "no verdict (exit code 139)", True), ("good/other/x", "any", "accepted", False),
            ("good/other/x", "derived", "accepted", True), ("good/other/x", "fresh", "accepted in part", True),
            ("good/other/x", "derived", "refused", False)):
        if is_wrong(name, kind, verdict) != want:
            print(f"self-test failed: {verdict} for {kind} of {name}", file=sys.stderr)
            return 1
    print("self-test passed")
    return 0


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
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
            wrong = is_wrong(name, kind, verdict)
            if wrong and a.keep:
                os.makedirs(a.keep, exist_ok=True)
                shutil.move(path, os.path.join(a.keep, f"{a.seed}-{n}.ndjson"))  # maybe to another file system
            else:
                os.unlink(path)
            return n, name, kind, what, verdict, text, wrong

        count, bad = collections.Counter(), 0
        with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
            for n, name, kind, what, verdict, text, wrong in pool.map(judge, enumerate(cases())):
                count[kind, verdict] += 1
                bad += wrong
                if wrong or verdict == "timeout":
                    print(f"{verdict}: mutant {n} of {name}, {kind}: {what[:300]} {text[:300]}", flush=True)
    for (kind, verdict), k in sorted(count.items()):
        print(f"{kind}: {k} {verdict}")
    print(f"seed {a.seed}: {sum(count.values())} mutants, {bad} wrong")
    return 1 if bad or not count else 0


if __name__ == "__main__":
    sys.exit(main())
