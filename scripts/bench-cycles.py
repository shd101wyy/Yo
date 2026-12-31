#!/usr/bin/env python3
"""The cycles of the generator and coroutine benchmarks under two emitters (plans/backlog/LOWERED_IR.md section 14.4).

    scripts/bench-cycles.py <dir> [--runs 7] [--count 4000000] [--core N] [--only gcc,W6,gen]

<dir> holds binaries named {generators,coroutines}.{clang,gcc}.{tree,yir}, built at -O2 from scripts/bench/*.yo under
YO_EMIT_VIA=tree and =yir. Both programs of a cell run in turn (A B A B) on one core. A run's cost is its cycles less
those of the same setup with the consumption switched off (BENCH_CONSUME=0), for each item. The setups are cells of their
own: a loop of `ArrayList.push` is what most programs have. Build the binaries with `yo compile`, so that they have the
command line that Yo gives the C compiler.

A cell is the median of its runs. It is OVER when it is more than 15 % over and every paired difference points the same
way. When the differences disagree the cell is measured again with 3 times the pairs and 4 times the items; if they
still disagree it is UNDECIDED, which is no pass. A column is OVER when its sum is more than 3 % over; the setups of
both programs are one column.

Exit 1 when something is OVER, 2 when nothing is and a cell is UNDECIDED.
"""
import argparse
import os
import statistics
import subprocess
import sys

CELL, SUM = 1.15, 1.03


def cycles(binary, env, core):
    out = subprocess.run(["taskset", "-c", str(core), os.environ.get("PERF", "perf"), "stat", "-x,", "-e", "cycles:u", binary],
                         env=dict(os.environ, **env), stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True).stderr
    for line in out.splitlines():
        field = line.split(",")
        if len(field) > 2 and field[2].startswith("cycles") and field[0].isdigit():
            return int(field[0])
    sys.exit(f"perf counts no cycles for {binary}: {out.strip()}")


def cells():
    for w in (3, 4, 5):
        yield "generators", "setup", f"W{w}", {"BENCH_W": str(w), "BENCH_GEN": "1", "BENCH_OUT": "0"}
    yield "coroutines", "setup", "P256", {"BENCH_W": "1", "BENCH_CORO": "1", "BENCH_CHUNK": "256"}
    for w in range(1, 9):
        for out in "01":
            if w == 8 and out == "1":
                continue
            for gen in "01":
                yield ("generators", f"{'out of line' if out == '1' else 'inlined'}, {'gen' if gen == '1' else 'hand'}", f"W{w}",
                       {"BENCH_W": str(w), "BENCH_GEN": gen, "BENCH_OUT": out})
    for chunk in ("1", "16", "256", "4096", "65536"):
        for coro in "01":
            yield "coroutines", "coro" if coro == "1" else "hand", f"P{chunk}", {"BENCH_W": "1", "BENCH_CORO": coro, "BENCH_CHUNK": chunk}
    for coro in "01":
        yield "coroutines", "coro" if coro == "1" else "hand", "M", {"BENCH_W": "2", "BENCH_CORO": coro}


def measure(a, program, cc, column, env, runs, count):
    env = dict(env, BENCH_COUNT=str(count))
    found = {"tree": [], "yir": []}
    for _ in range(runs):
        for via in found:
            binary = os.path.join(a.dir, f"{program}.{cc}.{via}")
            setup = cycles(binary, dict(env, BENCH_CONSUME="0"), a.core)
            found[via].append((setup if column == "setup" else cycles(binary, env, a.core) - setup) / count)
    return found


def judge(runs):
    tree, yir = statistics.median(runs["tree"]), statistics.median(runs["yir"])
    if yir <= tree * CELL:
        return tree, yir, ""
    return tree, yir, "OVER" if all(y > t for t, y in zip(runs["tree"], runs["yir"])) else "UNDECIDED"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir")
    ap.add_argument("--runs", type=int, default=7)
    ap.add_argument("--count", type=int, default=4000000)
    ap.add_argument("--core", type=int, default=max(os.sched_getaffinity(0)))
    ap.add_argument("--only", default="", help="words that a cell's line must hold, with commas between")
    a = ap.parse_args()
    bad, open_cells, columns = 0, 0, {}
    for cc in ("clang", "gcc"):
        for program, column, name, env in cells():
            words = f"{cc} {program} {column} {name}".replace(",", "").split()
            if not all(w in words for w in a.only.split(",") if w):
                continue
            runs = measure(a, program, cc, column, env, a.runs, a.count)
            tree, yir, note = judge(runs)
            if note == "UNDECIDED":
                runs = measure(a, program, cc, column, env, 3 * a.runs, 4 * a.count)
                tree, yir, note = judge(runs)
            if note == "UNDECIDED":
                gaps = sorted(y / t - 1 for t, y in zip(runs["tree"], runs["yir"]) if t > 0)
                note += f": pairs from {100 * gaps[0]:+.0f} % to {100 * gaps[-1]:+.0f} %"
            bad += note == "OVER"
            open_cells += note.startswith("UNDECIDED")
            total = columns.setdefault((cc, "both" if column == "setup" else program, column), [0.0, 0.0])
            total[0] += tree
            total[1] += yir
            print(f"{cc:5} {program:10} {column:18} {name:7} {tree:7.2f} -> {yir:7.2f} {note}", flush=True)
    for (cc, program, column), (tree, yir) in columns.items():
        over = yir > tree * SUM
        bad += over
        print(f"sum {cc:5} {program:10} {column:18} {tree:8.1f} -> {yir:8.1f} {100 * (yir / tree - 1):+6.1f} % {'OVER' if over else ''}")
    return 1 if bad else 2 if open_cells else 0


sys.exit(main())
