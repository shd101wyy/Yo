#!/usr/bin/env python3
"""The tables and gates of the async-generator authorship eval (plans/backlog/ASYNC_GENERATORS.md §8, AE).

Usage: summarize-ae.py <OUT of run-e-b.sh>        (EB_KIT is this directory; the script sets it)

The run is G-0c's harness (scripts/eval/generators/run-e-b.sh with EB_KIT=scripts/eval/async-generators):
arms H (a hand-written `Stream`) and K (`gen` with an `Io` parameter), three model tiers, ten samples,
one attempt and up to three repair rounds. The four gated tasks are ticks, pages, frames and alternate;
until_idle (an idle timeout around `next`, which measures AG16) is recorded and gates nothing.

Reads the same sample directories as summarize-e-b.py (it reuses its loader) and prints the pooled
first-attempt pass rates, the lines of passing solutions, the diagnostics by code, then the two gates:
  AE1  K's first-attempt pass rate >= H's - 5 points (the four gated tasks, pooled)
  AE2  passing K solutions have at most 0.70 of H's lines (mean over the gated tasks)
and, for until_idle, per arm: first-attempt pass rate, rounds to pass, and the codes of its diagnostics.
"""
import collections
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
os.environ["EB_KIT"] = HERE
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("summarize_e_b", os.path.join(HERE, "..", "generators", "summarize-e-b.py"))
seb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(seb)

GATED = ["ticks", "pages", "frames", "alternate"]
RECORDED = ["until_idle"]


def pooled(rows, arm, tasks):
    xs = [r for r in rows if r["arm"] == arm and r["task"] in tasks]
    n = len(xs)
    first = sum(r["first"] for r in xs)
    within = sum(r["pass_round"] is not None and r["pass_round"] <= 3 for r in xs)
    lines = [r["lines"] for r in xs if r["lines"] is not None]
    return n, first, within, (sum(lines) / len(lines) if lines else float("nan")), xs


def main():
    out = sys.argv[1]
    rows, cost, secs, sessions = seb.load(out)
    print("## First attempt, pooled over the four gated tasks, and the fifth task")
    print()
    print("| Arm | Task runs | First attempt | Within 3 rounds | Mean lines of passing tasks |")
    print("| --- | --- | --- | --- | --- |")
    stat = {}
    for arm in ("H", "K"):
        n, first, within, mean, _ = pooled(rows, arm, GATED)
        stat[arm] = (n, first, within, mean)
        print("| %s (gated) | %d | %d (%.1f%%) | %d (%.1f%%) | %.1f |" % (
            arm, n, first, seb.pct(first, n), within, seb.pct(within, n), mean))
    for arm in ("H", "K"):
        n, first, within, mean, _ = pooled(rows, arm, RECORDED)
        print("| %s (until_idle, recorded) | %d | %d (%.1f%%) | %d (%.1f%%) | %.1f |" % (
            arm, n, first, seb.pct(first, n), within, seb.pct(within, n), mean))
    print()
    print("## Diagnostics by code, round 0 and all rounds (task runs that reported it)")
    print()
    print("| Arm | Tasks | Round 0 | All rounds |")
    print("| --- | --- | --- | --- |")
    for arm in ("H", "K"):
        for label, tasks in (("gated", GATED), ("until_idle", RECORDED)):
            c0, call = collections.Counter(), collections.Counter()
            for r in rows:
                if r["arm"] == arm and r["task"] in tasks:
                    c0.update(r["codes"][0])
                    for rc in r["codes"]:
                        call.update(rc)
            f = lambda c: ", ".join("%s %d" % kv for kv in c.most_common()) or "-"
            print("| %s | %s | %s | %s |" % (arm, label, f(c0), f(call)))
    print()
    print("## Gates (ASYNC_GENERATORS.md §8, AE)")
    print()
    if stat["H"][0] and stat["K"][0]:
        hn, hf, _, hl = stat["H"]
        kn, kf, _, kl = stat["K"]
        ok1 = seb.pct(kf, kn) >= seb.pct(hf, hn) - 5
        print("AE1 first attempt: K %.1f%% >= H %.1f%% - 5: %s" % (seb.pct(kf, kn), seb.pct(hf, hn), "PASS" if ok1 else "MISS"))
        ratio = kl / hl if hl else float("nan")
        print("AE2 lines: K %.1f / H %.1f = %.2f <= 0.70: %s" % (kl, hl, ratio, "PASS" if ratio <= 0.70 else "MISS"))
    else:
        print("no samples for one of the arms: not judged")
    print("until_idle: recorded, not gated (it measures AG16: a `timeout` around an async generator's `next`)")


if __name__ == "__main__":
    main()
