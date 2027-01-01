#!/usr/bin/env python3
"""The answer of `yo check` does not depend on an order.

The modules of tests/orders/ are checked
  files:    together, `yo check a.yo b.yo ...`, in orders of the files;
  imports:  from one program that imports and uses them, in orders of its imports;
  one file: as one module that holds what all of them define, in orders of the parts.
Each module says in its first line what is expected, `// expect: accept` or
`// expect: <a part of the message of its first error>`. A module that is refused takes
part in `files` alone: a program that imports it is refused as a whole.

An order is a process of its own. Without --all the orders are a set in which any
three of the parts stand in each of their six orders, so a fault that needs at most
three parts in some order is met; --all runs every order.

Each name that a part imports or defines is its own, for `one file`.

usage, from the repository root:
  python3 scripts/check-orders.py <yo binary> [--all] [--jobs N] [--only files|imports|one-file]
"""
import argparse
import itertools
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

DIR = "tests/orders"
# What a program does with the modules that are accepted.
USES = {
    "derived": "_u_derived := pair_count(i32(1));",
    "drop": "_u_drop := guard_of(i32(1));",
    "methods": "_u_methods := methods_agree(i32(1));",
    "sent": "_u_sent := sent_number(i32(1));\n  _u_count := sent_count(i32(1));",
    "text": "_u_text := shown_number(i32(1));",
}


def orders(names, every):
    """Orders of `names`: all, or few that hold each three of them in each order."""
    perms = list(itertools.permutations(sorted(names)))
    if every:
        return perms
    k = min(3, len(names))
    left = set(itertools.permutations(names, k))
    picked = []
    while left:
        best = max(perms, key=lambda p: len(left & set(itertools.combinations(p, k))))
        picked.append(best)
        left -= set(itertools.combinations(best, k))
    return picked


def read_parts():
    parts = {}
    for f in sorted(os.listdir(DIR)):
        with open(os.path.join(DIR, f), encoding="utf-8") as src:
            text = src.read()
        m = re.match(r"// expect: (.+)\n", text)
        if f.endswith(".yo") and m:
            parts[f[:-3]] = (m.group(1), text)
        else:
            sys.exit(f"{DIR}/{f}: no first line `// expect: ...`")
    accepted = sorted(n for n, (e, _) in parts.items() if e == "accept")
    if accepted != sorted(USES):
        sys.exit(f"USES of this script names {sorted(USES)}, the accepted modules are {accepted}")
    return parts


def check(yo, std, cwd, files):
    r = subprocess.run([yo, "check", *files, "--std-path", std], cwd=cwd, capture_output=True, text=True, errors="replace")
    return r.returncode, (r.stdout + r.stderr).split("\n")


def first_errors(lines):
    """file -> its first error, from the `error...` and `--> file:line:col` lines."""
    found, pending = {}, None
    for l in lines:
        if re.match(r"(yo: )?error", l) and not l.startswith("yo: error: check:"):
            pending = l
        m = re.match(r"\s*--> (\S+?):(\d+:\d+)", l)
        if m and pending:
            found.setdefault(m.group(1), f"{pending} [{m.group(2)}]")
            pending = None
    if pending:
        found["?"] = pending
    return found


def run_files(yo, std, parts, order):
    files = [f"{n}.yo" for n in order]
    rc, lines = check(yo, std, DIR, files)
    errs = first_errors(lines)
    bad = []
    for n in order:
        want, got = parts[n][0], errs.pop(f"{n}.yo", "accept")
        if got == "accept" and not any(f"{n}.yo" in l and "evaluator OK" in l for l in lines):
            got = "no verdict"
        if (got != "accept") if want == "accept" else (want not in got):
            bad.append(f"{n}.yo: expected {want}, got {got}")
    bad += [f"{f}: {e}" for f, e in errs.items()]
    want_rc = int(any(parts[n][0] != "accept" for n in order))
    if rc != want_rc and not bad:
        bad.append(f"exit code {rc}, expected {want_rc}")
    return bad


def run_program(yo, std, text):
    with tempfile.TemporaryDirectory() as d:
        with open(os.path.join(d, "main.yo"), "w", encoding="utf-8") as out:
            out.write(text)
        rc, lines = check(yo, std, d, ["main.yo"])
    return [] if rc == 0 else [*first_errors(lines).values()] or [f"exit code {rc}"]


def main_of(order):
    return "main :: (fn() -> unit)({\n  " + "\n  ".join(USES[n] for n in order) + "\n});\nexport(main);\n"


def run_imports(yo, std, parts, order):
    here = os.path.abspath(DIR)
    heads = []
    for n in order:
        names = re.search(r"^export\((.*)\);$", parts[n][1], re.M).group(1)
        heads.append(f'{{ {names} }} :: import("{here}/{n}.yo");')
    return run_program(yo, std, "\n".join(heads) + "\n" + main_of(sorted(order)))


def run_one_file(yo, std, parts, order):
    bodies = [re.sub(r"^export\(.*\);$", "", parts[n][1], flags=re.M) for n in order]
    return run_program(yo, std, "\n".join(bodies) + "\n" + main_of(sorted(order)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("yo")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--only", choices=["files", "imports", "one-file"])
    a = ap.parse_args()
    yo, std, parts = os.path.abspath(a.yo), os.path.abspath("std"), read_parts()
    accepted = [n for n, (e, _) in parts.items() if e == "accept"]
    kinds = [("files", run_files, list(parts)), ("imports", run_imports, accepted), ("one-file", run_one_file, accepted)]
    jobs = [(k, f, o) for k, f, ns in kinds if a.only in (None, k) for o in orders(ns, a.all)]
    failed = 0
    with ThreadPoolExecutor(a.jobs) as ex:
        for (k, _, o), bad in zip(jobs, ex.map(lambda j: j[1](yo, std, parts, j[2]), jobs)):
            failed += bool(bad)
            for b in bad:
                print(f"FAIL {k} {' '.join(o)}: {b[:300]}", flush=True)
    print(f"check-orders: {len(jobs)} orders, {failed} failed")
    sys.exit(bool(failed))


main()
