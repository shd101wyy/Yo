#!/usr/bin/env python3
"""Summarize a surface-audit run (run.py) as Markdown tables.

Usage: summarize.py <OUT> [--weakest haiku]

Reads <OUT>/<model>-<arm>-<sample>/{session-R.json, grade-R.jsonl, grade-R-raw.jsonl}; a sample counts
once it has `done`. Round 0 is the first attempt; round R is the R-th repair.

Definitions
  first-attempt pass   an item passes on round 0 (checks, builds and prints the expected output).
  rounds to pass       the round of the item's first pass; an item still failing after the last repair
                       counts as ROUNDS + 1 and is listed as unresolved.
  attribution          a failing item is charged to the forms its diagnostic codes name (CODE_FORM), else
                       to its primary form (tasks.tsv); an item with several mapped codes splits evenly.
  repair tokens        the output tokens of repair round R, split evenly over the items that failed
                       before it, charged to those items' attributed forms (the first attempt's tokens
                       are common to every form and are not split).
  ceiling              the points of first-attempt pass an arm would gain on the weakest tier if every
                       item charged to the form had passed first time (an upper bound for TD-3).
"""
import collections
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1]
WEAKEST = sys.argv[sys.argv.index("--weakest") + 1] if "--weakest" in sys.argv else "haiku"
MODELS = ["haiku", "sonnet", "opus"]
ARMS = ["pack", "nopack", "fix"]

# diagnostic code -> the surface form that the code is about
# E0003 and E0010 name their form (see forms_of); every other failure is placed by LINE_RULES on the
# diagnostic's quoted source line (E0008, the paren-less call, is raised for a foreign `fn f(a) {` and
# for `while c {` alike).
FORM_NAMES = {}


def load_tasks():
    rows = [l.rstrip("\n").split("\t") for l in open(os.path.join(HERE, "tasks.tsv"))][1:]
    return {r[0]: (r[1], [x for x in (r[2] if len(r) > 2 else "").split(",") if x]) for r in rows}


TASKS = load_tasks()


def jl(path):
    return [json.loads(l) for l in open(path) if l.strip()] if os.path.exists(path) else None


def samples():
    out = []
    for d in sorted(os.listdir(OUT)):
        p = os.path.join(OUT, d)
        if not os.path.exists(os.path.join(p, "done")):
            continue
        model, arm, n = d.rsplit("-", 2) if d.count("-") == 2 else (None, None, None)
        if model not in MODELS or arm not in ARMS:
            continue
        rounds = []
        r = 0
        while os.path.exists(os.path.join(p, "grade-%d.jsonl" % r)):
            rows = jl(os.path.join(p, "grade-%d.jsonl" % r))
            ses = json.load(open(os.path.join(p, "session-%d.json" % r)))
            rows = {x["task"]: x for x in rows if "task" in x}
            for x in rows.values():
                x["codes"] = [c or "uncoded" for c in x["codes"]]
            head = [x for x in jl(os.path.join(p, "grade-%d.jsonl" % r)) if "file" in x]
            raw = jl(os.path.join(p, "grade-%d-raw.jsonl" % r))
            rounds.append({"rows": rows, "ses": ses, "file": head[0] if head else {},
                           "raw": {x["task"]: x for x in raw if "task" in x} if raw else None})
            r += 1
        out.append({"model": model, "arm": arm, "n": int(n), "rounds": rounds, "dir": p})
    return out


def pct(a, b):
    return "%.0f%%" % (100.0 * a / b) if b else "-"


SRC_LINE = re.compile(r"^\s*\d+ \| (.*)$", re.M)
LINE_RULES = [  # (pattern on the quoted source line, form), first match wins
    (r"\.into\(", "typed_literals:into_conversion"),  # Rust's `x.into()` for `T(x)`
    (r"\bif\(.*,\s*[A-Za-z_][\w.*]*(\([^()]*\))?\s*=\s*[^=]", "control_flow:if_assignment"),  # `if(c, x = v)`
    (r"^h_\w+ ::", "function_definition"),  # the harness line: the form before it is unbalanced
    (r"\b(struct|enum)\b", "type_definition"),
    (r"\b(trait|impl)\b", "trait_impl"),
    (r"^\s*(fn\b|[A-Za-z_]\w*\s*::\s*(\(|<|fn\b|\w+\s*\())", "function_definition"),
    (r"\bmatch\b", "pattern_match"),
    (r"\b(if|while|cond|return|for|break|continue|else|loop)\b", "control_flow"),
    (r"(:=|\blet\b|\bmut\b|\bvar\b)", "bindings"),
]


def e0003_kind(diag):
    """What the adjacent operators were: the hint of E0003 names it."""
    if "annotated binding" in diag:
        return "annotated_binding"
    if "whole condition" in diag:
        return "cond_arm_condition"
    return "arithmetic_mix"


def forms_of(task, row):
    """The forms a failing item is charged to: E0003 and E0010 name theirs (E0003 is split by what was
    mixed: no_precedence:annotated_binding, no_precedence:cond_arm_condition, no_precedence:arithmetic_mix);
    any other failure of the checker is placed by LINE_RULES on the first diagnostic's quoted source line;
    a program that checked but printed the wrong output is charged to the item's primary form."""
    codes = row.get("codes", [])
    if "E0003" in codes:
        return ["no_precedence:" + e0003_kind(row.get("diag", ""))]
    if "E0010" in codes:
        return ["compound_assignment"]
    if not row.get("check", True):
        m = SRC_LINE.search(row.get("diag", ""))
        if m:
            for pat, form in LINE_RULES:
                if re.search(pat, m.group(1)):
                    return [form]
    return [TASKS[task][0]]


def table(head, rows):
    out = ["| " + " | ".join(head) + " |", "|" + "|".join(" --- " for _ in head) + "|"]
    out += ["| " + " | ".join(str(c) for c in r) + " |" for r in rows]
    return "\n".join(out)


def main():
    S = samples()
    print("## Runs\n")
    cnt = collections.Counter((s["model"], s["arm"]) for s in S)
    cost = collections.defaultdict(float)
    sess = collections.Counter()
    for s in S:
        for r in s["rounds"]:
            cost[(s["model"], s["arm"])] += r["ses"]["cost"]
            sess[(s["model"], s["arm"])] += 1
    rows = [[m, a, cnt[(m, a)], sess[(m, a)], "%.2f" % cost[(m, a)]] for m in MODELS for a in ARMS]
    print(table(["model", "arm", "samples", "sessions", "cost USD"], rows))
    print("\nTotal cost: %.2f USD over %d sessions.\n" % (sum(cost.values()), sum(sess.values())))

    print("## A. First attempt, repairs, tokens (per sample; 29 items each)\n")
    rows = []
    for m in MODELS:
        for a in ARMS:
            ss = [s for s in S if s["model"] == m and s["arm"] == a]
            if not ss:
                continue
            n = len(ss) * len(TASKS)
            p0 = sum(1 for s in ss for t in TASKS if s["rounds"][0]["rows"][t]["pass"])
            pf = sum(1 for s in ss for t in TASKS if s["rounds"][-1]["rows"][t]["pass"])
            allpass0 = sum(1 for s in ss if all(s["rounds"][0]["rows"][t]["pass"] for t in TASKS))
            out0 = sum(s["rounds"][0]["ses"]["output"] for s in ss) / len(ss)
            outall = sum(r["ses"]["output"] for s in ss for r in s["rounds"]) / len(ss)
            rds = sum(len(s["rounds"]) - 1 for s in ss) / len(ss)
            rows.append([m, a, len(ss), pct(p0, n), pct(allpass0, len(ss)), pct(pf, n), "%.2f" % rds,
                         "%.0f" % out0, "%.0f" % outall, "%.2f" % (sum(cost_of(s) for s in ss) / len(ss))])
    print(table(["model", "arm", "n", "first-attempt pass", "all items first time", "pass after repairs",
                 "repair rounds", "output tokens (attempt 0)", "output tokens (all)", "USD"], rows))

    print("\n## B. Per item: first-attempt pass and mean rounds to pass (unresolved = ROUNDS+1)\n")
    rows = []
    for t in TASKS:
        row = [t, TASKS[t][0]]
        for m in MODELS:
            for a in ARMS:
                ss = [s for s in S if s["model"] == m and s["arm"] == a]
                if not ss:
                    row.append("-")
                    continue
                p0 = sum(1 for s in ss if s["rounds"][0]["rows"][t]["pass"])
                rt = []
                for s in ss:
                    first = next((i for i, r in enumerate(s["rounds"]) if r["rows"][t]["pass"]), None)
                    rt.append(first if first is not None else 4)
                row.append("%s / %.1f" % (pct(p0, len(ss)), sum(rt) / len(rt)))
        rows.append(row)
    print(table(["item", "primary form"] + ["%s %s" % (m, a) for m in MODELS for a in ARMS], rows))

    print("\n## C. Diagnostics by code on the first attempt (failing items; an item can carry several codes)\n")
    codes = collections.Counter()
    percell = collections.defaultdict(collections.Counter)
    for s in S:
        for t in TASKS:
            r = s["rounds"][0]["rows"][t]
            if r["pass"]:
                continue
            cs = r["codes"] or (["wrong-output"] if r["check"] else ["no-code"])
            for c in cs:
                codes[c] += 1
                percell[c][(s["model"], s["arm"])] += 1
    rows = [[c, n] + [percell[c][(m, a)] for m in MODELS for a in ARMS] for c, n in codes.most_common()]
    print(table(["code", "items"] + ["%s %s" % (m, a) for m in MODELS for a in ARMS], rows))

    print("\n### Diagnostics by code over every round (failing item-rounds; a repair round exposes the next error)\n")
    allc = collections.Counter()
    cell = collections.defaultdict(collections.Counter)
    for s in S:
        for rnd in s["rounds"]:
            for t in TASKS:
                r = rnd["rows"][t]
                if not r["pass"]:
                    for c in r["codes"] or ["wrong-output"]:
                        allc[c] += 1
                        cell[c][(s["model"], s["arm"])] += 1
    print(table(["code", "item-rounds"] + ["%s %s" % (m, a) for m in MODELS for a in ARMS],
                [[c, n] + [cell[c][(m, a)] for m in MODELS for a in ARMS] for c, n in allc.most_common()]))

    print("\n### Failures with no code, by message (first attempt)\n")
    msgs = collections.Counter()
    for s in S:
        for t in TASKS:
            r = s["rounds"][0]["rows"][t]
            if not r["pass"] and r["codes"] == ["uncoded"]:
                msgs[(s["arm"], re.sub(r"\s+", " ", r["diag"].split("\n")[0])[:110])] += 1
    print(table(["arm", "message", "items"], [[a, m, n] for (a, m), n in msgs.most_common(15)]))
    print("\n### E0003 by what was mixed (first attempt)\n")
    e3 = collections.Counter()
    for s in S:
        for t in TASKS:
            r = s["rounds"][0]["rows"][t]
            if "E0003" in r["codes"]:
                e3[(s["arm"], s["model"], e0003_kind(r["diag"]))] += 1
    print(table(["arm", "model", "kind", "items"], [[a, m, k, n] for (a, m, k), n in sorted(e3.items())]))

    print("\n## D0. First-attempt pass and rounds to pass on each form's primary items\n")
    prim = sorted({v[0] for v in TASKS.values()})
    rows = []
    for f in prim:
        ts = [t for t in TASKS if TASKS[t][0] == f]
        row = [f, len(ts)]
        for m in MODELS:
            for a in ARMS:
                ss = [s for s in S if s["model"] == m and s["arm"] == a]
                if not ss:
                    row.append("-")
                    continue
                p0 = sum(1 for s in ss for t in ts if s["rounds"][0]["rows"][t]["pass"])
                rr = []
                for s in ss:
                    for t in ts:
                        first = next((i for i, r in enumerate(s["rounds"]) if r["rows"][t]["pass"]), None)
                        rr.append(first if first is not None else 4)
                row.append("%s / %.2f" % (pct(p0, len(ss) * len(ts)), sum(rr) / len(rr)))
        rows.append(row)
    print(table(["form (primary items)", "items"] + ["%s %s" % (m, a) for m in MODELS for a in ARMS], rows))

    print("\n## D. Forms ranked by cost (all tiers pooled; weakest tier = %s)\n" % WEAKEST)
    forms = None
    for arm in ARMS:
        rows = form_rows(S, arm, forms)
        print("\n### Arm %s\n" % arm)
        print(table(["rank", "form", "items charged (first attempt)", "per sample"] +
                    ["ceiling %s (points)" % m for m in MODELS] +
                    ["%s first-attempt fail on its primary items" % WEAKEST, "mean rounds to pass (primary items)",
                     "repair output tokens per sample", "share of output tokens", "crosses TD-3 (upper bound)"], rows))

    print("\n## E. `yo context` queries (arms pack and fix; chars are the tool reply's, tokens = chars / 4; one row per query kind counts the Bash calls that ran exactly one `yo context`, the last row the calls that chained several, whose reply sizes add up)\n")
    kinds = collections.defaultdict(list)
    per_sample = []
    for s in S:
        if s["arm"] == "nopack":
            continue
        tot = 0
        n_inv = 0
        for r in s["rounds"]:
            for q in r["ses"]["context"]:
                kinds[kind_of(q["cmd"]) if q["cmd"].count("yo context") == 1 else "(batched: several in one Bash call)"].append(q["chars"])
                tot += q["chars"]
                n_inv += q["cmd"].count("yo context")
        per_sample.append((s["model"], tot, sum(len(r["ses"]["context"]) for r in s["rounds"]), n_inv))
    rows = [[k, len(v), "%.0f" % (sum(v) / len(v) / 4), "%.0f" % (sorted(v)[len(v) // 2] / 4), "%d" % (max(v) / 4),
             "%d" % sum(1 for x in v if x / 4 > 2000), "%.0f" % (sum(v) / 4)] for k, v in sorted(kinds.items())]
    print(table(["query kind", "calls", "mean tokens", "median tokens", "max tokens", "calls over 2,000 tokens", "total tokens"], rows))
    print()
    rows = []
    for m in MODELS:
        ps = [x for x in per_sample if x[0] == m]
        if ps:
            rows.append([m, len(ps), "%.1f" % (sum(x[2] for x in ps) / len(ps)), "%.1f" % (sum(x[3] for x in ps) / len(ps)), "%.0f" % (sum(x[1] for x in ps) / len(ps) / 4)])
    print(table(["model", "samples", "Bash calls per sample", "`yo context` invocations per sample", "tokens returned per sample"], rows))

    print("\n## G. Items still failing after the last repair round (sample count, final diagnostic codes)\n")
    rows = []
    for a in ARMS:
        for m in MODELS:
            ss = [s for s in S if s["model"] == m and s["arm"] == a]
            left = collections.defaultdict(lambda: [0, collections.Counter()])
            for s in ss:
                for t in TASKS:
                    r = s["rounds"][-1]["rows"][t]
                    if not r["pass"]:
                        left[t][0] += 1
                        for c in r["codes"] or ["wrong-output"]:
                            left[t][1][c] += 1
            for t, (n, cs) in sorted(left.items(), key=lambda kv: -kv[1][0]):
                rows.append([a, m, t, "%d of %d" % (n, len(ss)), ", ".join("%s x%d" % kv for kv in cs.most_common(3))])
    print(table(["arm", "model", "item", "samples still failing", "final codes"], rows))

    print("\n## F. What `yo fix` did between attempts (arm fix)\n")
    rows = []
    for m in MODELS:
        ss = [s for s in S if s["model"] == m and s["arm"] == "fix"]
        if not ss:
            continue
        raw_ok = fix_ok = rounds_n = 0
        fixed_codes = collections.Counter()
        for s in ss:
            for r in s["rounds"]:
                if not r["raw"]:
                    continue
                rounds_n += 1
                for t in TASKS:
                    a, b = r["raw"][t]["check"], r["rows"][t]["check"]
                    raw_ok += a
                    fix_ok += b
                    if b and not a:
                        for c in r["raw"][t]["codes"]:
                            fixed_codes[c] += 1
        rows.append([m, len(ss), rounds_n * len(TASKS), raw_ok, fix_ok, ", ".join("%s x%d" % kv for kv in fixed_codes.most_common()) or "-"])
    print(table(["model", "samples", "graded items", "check ok before fix", "check ok after fix", "codes whose items `yo fix` repaired"], rows))


def kind_of(cmd):
    c = cmd.replace("~/.local/bin/", "").strip()
    if "--search" in c:
        return "--search"
    if "--doc" in c:
        return "--doc"
    if "--list" in c:
        return "--list"
    parts = c.split()
    if parts[:2] == ["yo", "context"] and len(parts) == 2:
        return "pack (bare)"
    return "<module> [name]"


def cost_of(s):
    return sum(r["ses"]["cost"] for r in s["rounds"])


def keys_of(forms):
    """A sub-form `a:b` also counts toward its parent `a`."""
    out = list(forms)
    out += [f.split(":")[0] for f in forms if ":" in f]
    return out


def form_rows(S, arm, forms):
    ss = [s for s in S if s["arm"] == arm]
    if not ss:
        return []
    N = len(TASKS)
    charged = collections.Counter()
    by_tier = collections.defaultdict(collections.Counter)
    rep_tok = collections.Counter()
    tot_tok = sum(r["ses"]["output"] for s in ss for r in s["rounds"])
    for s in ss:
        for ri, rnd in enumerate(s["rounds"]):
            failing_before = [t for t in TASKS if ri > 0 and not s["rounds"][ri - 1]["rows"][t]["pass"]]
            for t in failing_before:
                fs = forms_of(t, s["rounds"][ri - 1]["rows"][t])
                for f in keys_of(fs):
                    rep_tok[f] += rnd["ses"]["output"] / len(failing_before) / len(fs)
        r0 = s["rounds"][0]["rows"]
        for t in TASKS:
            if not r0[t]["pass"]:
                fs = forms_of(t, r0[t])
                for f in keys_of(fs):
                    charged[f] += 1.0 / len(fs)
                    by_tier[s["model"]][f] += 1.0 / len(fs)
    prim_fail, prim_rounds = {}, {}
    weak = [s for s in ss if s["model"] == WEAKEST]
    for f in {v[0] for v in TASKS.values()}:
        ts = [t for t in TASKS if TASKS[t][0] == f]
        w = [(s, t) for s in weak for t in ts]
        prim_fail[f] = pct(sum(1 for s, t in w if not s["rounds"][0]["rows"][t]["pass"]), len(w))
        rr = []
        for s in ss:
            for t in ts:
                first = next((i for i, r in enumerate(s["rounds"]) if r["rows"][t]["pass"]), None)
                rr.append(first if first is not None else 4)
        prim_rounds[f] = "%.2f" % (sum(rr) / len(rr))
    names = sorted(set(charged) | set(prim_fail), key=lambda f: (-charged[f], -rep_tok[f], f))
    rows = []
    for i, f in enumerate(names, 1):
        cells = []
        flags = []
        for m in MODELS:
            n = len([s for s in ss if s["model"] == m]) * N
            pts = 100.0 * by_tier[m][f] / n if n else None
            cells.append("%.1f" % pts if pts is not None else "-")
            if m == WEAKEST and pts is not None and pts >= 10:
                flags.append(">=10 pts on %s" % m)
        share = 100.0 * rep_tok[f] / tot_tok if tot_tok else 0
        if share >= 20:
            flags.append(">=20% of tokens")
        rows.append([i, f, "%.1f" % charged[f], "%.2f" % (charged[f] / len(ss))] + cells +
                    [prim_fail.get(f, "-"), prim_rounds.get(f, "-"), "%.0f" % (rep_tok[f] / len(ss)),
                     "%.1f%%" % share, "; ".join(flags) or "-"])
    return rows


if __name__ == "__main__":
    main()
