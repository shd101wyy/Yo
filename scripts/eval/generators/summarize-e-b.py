#!/usr/bin/env python3
"""The tables and gates of the E-b gate run (plans/reference/GENERATORS.md §9.3, M2).

Usage: summarize-e-b.py <OUT of run-e-b.sh> [G6 code, e.g. E0950]
       (EB_KIT: the kit directory, default e-b; its tasks.txt, if any, lists the tasks)

Reads every <model>-<arm>-<sample>/ directory (finished or not: an unfinished sample counts
what it has graded) and prints: first-attempt passes per model, arm and task; the pooled
first-attempt and within-three-rounds pass rates; rounds to pass; solution lines of passing
tasks (each at the round it first passed); diagnostics by code; cost; then E1, E2 and E3.
Writes <OUT>/tasks.tsv, one line per sample and task.
"""
import collections
import glob
import json
import os
import re
import sys

EB = os.environ.get("EB_KIT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "e-b")
TASKS = ["flatten", "runs", "chunks", "words", "merge", "ramps"]
if os.path.exists(os.path.join(EB, "tasks.txt")):
    TASKS = open(os.path.join(EB, "tasks.txt")).read().split()
MODELS = ["haiku", "sonnet", "opus"]


def load(out):
    rows = []
    cost = collections.defaultdict(float)
    secs = collections.defaultdict(int)
    sessions = collections.Counter()
    for d in sorted(glob.glob(os.path.join(out, "*-*-*"))):
        m = re.match(r"(\w+)-([HK])-(\d+)$", os.path.basename(d))
        if not m or not os.path.isdir(d):
            continue
        model, arm, sample = m.group(1), m.group(2), int(m.group(3))
        for cj in glob.glob(os.path.join(d, "claude-*.json")):
            try:
                cost[arm] += float(json.load(open(cj)).get("total_cost_usd") or 0)
            except Exception:
                pass
            sessions[arm] += 1
        for s in glob.glob(os.path.join(d, "session-*")):
            parts = open(s).read().split()
            if len(parts) == 2:
                secs[arm] += int(parts[1])
        rounds = []
        r = 0
        while os.path.exists(os.path.join(d, "grade-%d.jsonl" % r)):
            g = {}
            for l in open(os.path.join(d, "grade-%d.jsonl" % r)):
                if l.strip():
                    j = json.loads(l)
                    g[j["task"]] = j
            if not g and not os.path.exists(os.path.join(d, "work", "solution-%d.yo" % r)):
                g = {}  # the session wrote no file: every task fails this round
            elif len(g) < len(TASKS):
                break  # still being graded
            rounds.append(g)
            r += 1
        if not rounds:
            continue
        for t in TASKS:
            per = [rd.get(t, {}) for rd in rounds]
            pr = next((i for i, x in enumerate(per) if x.get("pass")), None)
            rows.append({
                "model": model, "arm": arm, "sample": sample, "task": t,
                "first": bool(per[0].get("pass")), "pass_round": pr,
                "lines": per[pr]["lines"] if pr is not None else None,
                "codes": [x.get("codes", []) for x in per],
                "done": os.path.exists(os.path.join(d, "done")),
            })
    return rows, cost, secs, sessions


def pct(a, b):
    return 100.0 * a / b if b else float("nan")


def main():
    out = sys.argv[1]
    g6 = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("G6_CODE", "")
    rows, cost, secs, sessions = load(out)
    with open(os.path.join(out, "tasks.tsv"), "w") as fh:
        fh.write("model\tarm\tsample\ttask\tfirst\tpass_round\tlines\tcodes_by_round\n")
        for r in rows:
            fh.write("%s\t%s\t%d\t%s\t%d\t%s\t%s\t%s\n" % (
                r["model"], r["arm"], r["sample"], r["task"], r["first"],
                "-" if r["pass_round"] is None else r["pass_round"],
                "-" if r["lines"] is None else r["lines"],
                "|".join(",".join(c) or "-" for c in r["codes"])))

    by = collections.defaultdict(list)
    for r in rows:
        by[(r["model"], r["arm"], r["task"])].append(r)
    models = [m for m in MODELS if any(r["model"] == m for r in rows)] + sorted(
        {r["model"] for r in rows} - set(MODELS))

    print("## First-attempt passes (of samples), per task")
    print()
    print("| Model | Arm | " + " | ".join(TASKS) + " | all %d |" % len(TASKS))
    print("| --- | --- | " + " | ".join("---" for _ in TASKS) + " | --- |")
    for m in models:
        for a in ("H", "K"):
            cells = []
            for t in TASKS:
                xs = by[(m, a, t)]
                cells.append("%d/%d" % (sum(x["first"] for x in xs), len(xs)))
            samples = {x["sample"] for t in TASKS for x in by[(m, a, t)]}
            alln = sum(all(any(x["sample"] == s and x["first"] for x in by[(m, a, t)]) for t in TASKS) for s in samples)
            print("| %s | %s | %s | %d/%d |" % (m, a, " | ".join(cells), alln, len(samples)))
    print()

    stat = {}
    print("## Pooled")
    print()
    print("| Arm | Task runs | First attempt | Within 3 rounds | Rounds to pass (0/1/2/3/never) | Mean lines of passing tasks |")
    print("| --- | --- | --- | --- | --- | --- |")
    for a in ("H", "K"):
        xs = [r for r in rows if r["arm"] == a]
        n = len(xs)
        first = sum(r["first"] for r in xs)
        within = sum(r["pass_round"] is not None and r["pass_round"] <= 3 for r in xs)
        hist = collections.Counter(r["pass_round"] for r in xs)
        lines = [r["lines"] for r in xs if r["lines"] is not None]
        mean = sum(lines) / len(lines) if lines else float("nan")
        stat[a] = (n, first, within, mean)
        print("| %s | %d | %d (%.1f%%) | %d (%.1f%%) | %s | %.1f |" % (
            a, n, first, pct(first, n), within, pct(within, n),
            "/".join(str(hist.get(k, 0)) for k in (0, 1, 2, 3, None)), mean))
    print()
    print("Mean lines per task, H / K:", ", ".join(
        "%s %s" % (t, "/".join(
            ("%.1f" % (sum(v) / len(v))) if v else "-"
            for v in ([r["lines"] for r in rows if r["arm"] == a and r["task"] == t and r["lines"] is not None] for a in ("H", "K"))))
        for t in TASKS))
    print()

    print("## Diagnostics by code (task runs that reported it)")
    print()
    print("| Arm | Round 0 | All rounds |")
    print("| --- | --- | --- |")
    for a in ("H", "K"):
        c0, call = collections.Counter(), collections.Counter()
        for r in rows:
            if r["arm"] != a:
                continue
            for c in r["codes"][0]:
                c0[c] += 1
            for rc in r["codes"]:
                for c in rc:
                    call[c] += 1
        f = lambda c: ", ".join("%s %d" % kv for kv in c.most_common()) or "-"
        print("| %s | %s | %s |" % (a, f(c0), f(call)))
    print()
    print("Sessions, cost, time: " + "; ".join(
        "%s %d sessions USD %.2f %d s" % (a, sessions[a], cost[a], secs[a]) for a in ("H", "K")))
    unfinished = len({(r["model"], r["arm"], r["sample"]) for r in rows if not r["done"]})
    if unfinished:
        print("UNFINISHED samples: %d" % unfinished)
    print()

    print("## Gates (§9.3, M2)")
    print()
    if "H" in stat and "K" in stat and stat["H"][0] and stat["K"][0]:
        hn, hf, hw, hl = stat["H"]
        kn, kf, kw, kl = stat["K"]
        e2a = pct(kf, kn) >= pct(hf, hn) - 5
        e2b = pct(kw, kn) >= pct(hw, hn) - 2
        print("E2 first attempt: K %.1f%% >= H %.1f%% - 5: %s" % (pct(kf, kn), pct(hf, hn), "PASS" if e2a else "MISS"))
        print("E2 within 3 rounds: K %.1f%% >= H %.1f%% - 2: %s" % (pct(kw, kn), pct(hw, hn), "PASS" if e2b else "MISS"))
        if pct(kf, kn) >= pct(hf, hn) + 10:
            print("   (K >= H + 10 points: a correctness gain, recorded)")
        ratio = kl / hl if hl else float("nan")
        print("E3 lines: K %.1f / H %.1f = %.2f <= 0.80: %s" % (kl, hl, ratio, "PASS" if ratio <= 0.80 else "MISS"))
    owned = [r for r in rows if r["arm"] == "K" and r["task"] == "words"]
    if owned:
        if not g6:
            print("E1: no G6 code given (second argument or G6_CODE): not judged")
        else:
            hit = [r for r in owned if g6 in r["codes"][0]]
            rep = [r for r in hit if r["pass_round"] is not None and r["pass_round"] <= 1]
            a = pct(len(hit), len(owned)) > 25
            b = pct(len(rep), len(hit)) < 80 if hit else False
            print("E1 owned source, arm K: %d/%d first attempts fail on G6 (%s) = %.1f%% (> 25%%: %s); "
                  "%d/%d of those pass after one repair round (< 80%%: %s): %s" % (
                      len(hit), len(owned), g6, pct(len(hit), len(owned)), a, len(rep), len(hit), b,
                      "MISS" if (a and b) else "PASS"))


if __name__ == "__main__":
    main()
