#!/usr/bin/env python3
"""The tables of the proved-arm eval; `run.py summary` calls it."""
import collections
import json
import random
import re
from pathlib import Path


def wilson(k, n, z=1.96):
    if not n:
        return (0.0, 1.0)
    p, d = k / n, 1 + z * z / n
    m, h = p + z * z / (2 * n), z * ((p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5)
    return max(0.0, (m - h) / d), min(1.0, (m + h) / d)


def ok(x, arm):
    return x["lenient" if arm == "lenient" else "proved"]


def rate(k, n):
    lo, hi = wilson(k, n)
    return f"{k} of {n} = {100 * k / n:.0f}% ({100 * lo:.0f} to {100 * hi:.0f})" if n else "none"


def main(out):
    samples = collections.defaultdict(dict)  # model -> (arm, task, n) -> grades
    for d in sorted(p for p in Path(out).iterdir() if (p / "done").exists()):
        model, arm, task, n = d.name.split("+")
        samples[model][(arm, task, int(n))] = [json.loads((d / f"grade-{k}.json").read_text()) for k in range(9) if (d / f"grade-{k}.json").exists()]
    money, tokens = collections.Counter(), collections.defaultdict(collections.Counter)
    for l in (Path(out) / "costs.tsv").read_text().splitlines():
        _, name, t, _, usd = l.split("\t")
        key = tuple(name.split("+")[:2])
        money[key] += float(usd)
        t = json.loads(t)
        if t:
            tokens[key].update({"turns": 1, "input": t["input"], "cached": t["cache"]["read"], "output": t["output"], "reasoning": t["reasoning"]})
    for model, s in samples.items():
        tasks, arms = sorted({k[1] for k in s}), sorted({k[0] for k in s})
        print(f"\n## {model}\n")
        for arm in arms:
            g = [v for k, v in s.items() if k[0] == arm]
            for r in range(4):
                print(f"- {arm}, passed after {r} repair(s): {rate(sum(any(ok(x, arm) for x in v[: r + 1]) for v in g), len(g))}")
            print(f"- {arm}: {money[(model, arm)]:.2f} USD, {dict(tokens[(model, arm)])}")
        g = [v for k, v in s.items() if k[0] == "lenient"]
        print(f"- lenient answers that passed and whose checks were all proved, unasked: {rate(sum(v[-1]['proved'] for v in g if v[-1]['lenient']), sum(v[-1]['lenient'] for v in g))}")
        for other in [a for a in arms if a != "lenient" and "lenient" in arms]:
            rnd = random.Random(1)

            def diff(ts):
                f = lambda arm: [any(ok(x, arm) for x in v) for t in ts for k, v in s.items() if k[0] == arm and k[1] == t]
                a, b = f("lenient"), f(other)
                return 100 * (sum(a) / len(a) - sum(b) / len(b))
            boot = sorted(diff([rnd.choice(tasks) for _ in tasks]) for _ in range(4000))
            print(f"- lenient minus {other} after three repairs: {diff(tasks):.1f} points; 95% of resamples of the tasks: {boot[100]:.1f} to {boot[3899]:.1f}")
        print("\n| Task | " + " | ".join(f"{a}: first, after 1, 2, 3 repairs" for a in arms) + " | proved unasked | `panic` in the last answer |\n| --- |" + " --- |" * (len(arms) + 2))
        for t in tasks:
            row = []
            for arm in arms:
                g = [v for k, v in s.items() if k[:2] == (arm, t)]
                row.append(", ".join(str(sum(any(ok(x, arm) for x in v[: r + 1]) for v in g)) for r in range(4)) + f" of {len(g)}")
            g = [v[-1] for k, v in s.items() if k[:2] == ("lenient", t)]
            row.append(f"{sum(x['proved'] for x in g)} of {len(g)}")
            row.append(", ".join(f"{a} {sum(v[-1]['panics'] > 0 for k, v in s.items() if k[:2] == (a, t))}" for a in arms))
            print(f"| {t} | " + " | ".join(row) + " |")
        for arm in arms:
            codes = collections.Counter(c for k, v in s.items() if k[0] == arm for x in v for c in sorted(set(x["codes"])))
            print(f"\n{arm}, answers with each error: " + ", ".join(f"{c} {n}" for c, n in codes.most_common()))
        why = collections.Counter((u["kind"], re.sub(r"`[^`]*`", "`…`", u["why"])) for k, v in s.items() if k[0] != "lenient" for x in v for u in x["unproved"])
        print("\nproved, lines that were not proved, over all answers:\n")
        for (kind, w), n in why.most_common(25):
            print(f"- {n} × {kind}: {w}")
        print("\nnot passed at the end: " + "; ".join(f"{a} {t} {n}: {','.join(v[-1]['codes']) or 'unproved ' + ', '.join(sorted({u['kind'] for u in v[-1]['unproved']}))}" for (a, t, n), v in sorted(s.items()) if not ok(v[-1], a)))


if __name__ == "__main__":
    import sys
    main(Path(sys.argv[1]))
