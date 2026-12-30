#!/usr/bin/env python3
"""The unproved checks of a report, by the first thing the prover did not know.

    yo check <paths> --std-path ./std --report --format json > after.json
    scripts/prove-causes.py after.json               # a table: cause, and kind of check
    scripts/prove-causes.py after.json --rows loop   # the rows of one cause
    scripts/prove-causes.py before.json after.json   # and which checks were gained and lost

std in about a minute: `yo check std/string std/encoding std/collections`.

The cause is approximate. The generator (src/verifier/yir/gen.yo) notes what it did not follow
in the order of the path, so the first one need not be the one that the proof lacks.
"""
import collections
import json
import sys

# (cause, texts of `_gap_text` in src/verifier/prove.yo)
CAUSES = [
    ("raw", ("with a raw pointer", "what is in memory", "a write to memory")),
    ("loop", ("what a loop does",)),
    ("function-value", ("a call through a function value",)),
    ("no-body", ("whose body is not at hand",)),
    ("size", ("too long to follow", "is recursive")),
    ("suspends", ("suspend",)),
    ("operator", ("an operation of a form", "a part of a compound value", "of a form that is not followed")),
    ("join", ("differs between two paths", "which way a branch goes")),
    ("global", ("the value of a global",)),
    ("drop", ("what a destructor does",)),
]


def cause(row):
    why = row["why"]
    if "limit: " in why or "took all the steps" in why:
        return "limit"
    said = row["unknown"][0] if row["unknown"] else why.split("does not know ", 1)[1] if "does not know " in why else ""
    for name, texts in CAUSES:
        if any(t in said for t in texts):
            return name
    if said:
        return "other"
    return "unreached" if "no path" in why else "nothing-said"


def load(path):
    with open(path) as f:
        checks = json.load(f)["checks"]
    # What a function's own entry checks for its caller is no failure of the prover.
    return [r for r in checks if r["status"] in ("proved", "runs") and "at the function's entry" not in r["why"]]


def name(row):
    return (row["at"], row["function"], row["instance"], row["kind"], row["callee"] or "")


def main():
    args = sys.argv[1:]
    only = None
    if "--rows" in args:
        i = args.index("--rows")
        only = args[i + 1]
        del args[i : i + 2]
    if len(args) not in (1, 2):
        sys.exit(__doc__)
    rows = load(args[-1])
    open_rows = [r for r in rows if r["status"] == "runs"]
    if only:
        for r in open_rows:
            if cause(r) == only:
                of = f" of {r['callee']}" if r["callee"] else ""
                print(f"{r['at']}: {r['function']}: {r['kind']}{of}: {r['why']}; {', '.join(r['unknown'])}")
        return
    print(f"{len(rows)} checks that a proof is looked for: {len(rows) - len(open_rows)} proved, {len(open_rows)} not")
    by = collections.Counter((cause(r), r["kind"]) for r in open_rows)
    kinds = [k for k, _ in collections.Counter(r["kind"] for r in open_rows).most_common()]
    print(f"{'cause':<16}{'all':>6}" + "".join(f"{k:>11}" for k in kinds))
    for c, n in collections.Counter(cause(r) for r in open_rows).most_common():
        print(f"{c:<16}{n:>6}" + "".join(f"{by[(c, k)] or '':>11}" for k in kinds))
    if len(args) == 2:
        counts = [collections.Counter(name(r) for r in rs if r["status"] == "proved") for rs in (load(args[0]), rows)]
        for sign, more in (("+", counts[1] - counts[0]), ("-", counts[0] - counts[1])):
            print(f"{sign}{sum(more.values())} proved")
            for (at, function, _, kind, callee), n in sorted(more.items()):
                print(f"  {sign}{n} {at}: {function}: {kind}{' of ' + callee if callee else ''}")


main()
