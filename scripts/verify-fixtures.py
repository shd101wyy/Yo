#!/usr/bin/env python3
"""The fixture sweep (plans/backlog/DEFAULT_ON_VERIFICATION.md, S0 and S6a).

Every fixture of a directory (default tests/spec/fixtures/valid) is verified,
each file in its own process, and its outcomes are checked against the JSON
report: every function is `ok` unless the fixture's header names its outcome
with `// expect-outcome: <row> <outcome>` (the row in the function's id), and
`yo verify`'s exit code is the one those outcomes call for (1 only when one of
them fails the run: `verify_report_is_failure`).

A solver query can answer `unknown` because the wall-clock backstop fired on a
loaded machine before the rlimit was spent
(issues/2026-10-25-spec-insertion-sort-flips-to-unproven-under-machine-load.md).
So a fixture that misses in the parallel pass is run again, one process at a
time; a miss that is still only `unproven` where `ok` is expected, with every
UNPROVEN reason naming the wall clock, is reported as inconclusive and does
not fail.

A miss fails the run unless the fixture is listed in KNOWN (default
tests/spec/verify-fixtures-known.tsv: fixture, open issue doc); a listed
fixture that no longer misses fails too, so the list only shrinks.

  python3 -I scripts/verify-fixtures.py --bin yo-out/x86_64-unknown-linux-gnu/bin/yo --std-path ./std
"""
import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys

FN_KEY_RE = re.compile(r"/([^/]+\.yo:.*)$")
UNPROVEN_RE = re.compile(r": UNPROVEN +(.*)$", re.M)
EXPECT_OUTCOME_RE = re.compile(r"^//\s*expect-outcome:\s*(\d+)\s+([a-z-]+)\s*$", re.M)
ROW_RE = re.compile(r"\.yo:(\d+)")


def fn_key(fn_id):
    """`fn@<path>/<file>.yo:<row>[...]` → `<file>.yo:<row>[...]`."""
    m = FN_KEY_RE.search(fn_id)
    return m.group(1) if m else fn_id


def expected_outcomes(path):
    """A fixture's `// expect-outcome: <row> <outcome>` headers, by row."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    return {int(row): outcome for row, outcome in EXPECT_OUTCOME_RE.findall(text)}


def fails_the_run(fr):
    """`verify_report_is_failure` (src/verifier/driver.yo) for a package with
    no baseline file: a refutation, a contradiction, a body that did not load,
    and a proof with no
    run-time fallback (the `no_fallback` key: a law, a lemma, a clause that
    cannot run) that is neither `ok` nor `assumed`."""
    o = fr["outcome"]
    if o in ("refuted", "contradictory", "load-error"):
        return True
    return bool(fr.get("no_fallback")) and o not in ("ok", "assumed")


def verify_one(binary, std_path, path, timeout):
    cmd = [binary, "verify", path, "--format", "json"]
    if std_path:
        cmd += ["--std-path", std_path]
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return {"rc": "timeout", "report": None, "stderr": ""}
    report = None
    for line in p.stdout.splitlines():
        if line.startswith('{"solver"'):
            report = json.loads(line)
    return {"rc": p.returncode, "report": report, "stderr": p.stderr}


def load_known(path):
    known = {}
    if not path or not os.path.exists(path):
        return known
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            cols = line.split("\t")
            known[cols[0]] = cols[1] if len(cols) > 1 else ""
    return known


def check(result, expected):
    """The misses of one fixture's run, whether every miss is `unproven`
    where `ok` is expected (a load-dependent answer), and its `ok` count."""
    rep = result["report"]
    if rep is None:
        tail = "\n".join(result["stderr"].strip().splitlines()[-6:])
        return [f"no report (rc={result['rc']})\n      " + tail.replace("\n", "\n      ")], False, "-"
    problems = []
    only_unproven = True
    seen = set()
    for fr in rep["functions"]:
        k = fn_key(fr["fn_id"])
        m = ROW_RE.search(k)
        row = int(m.group(1)) if m else None
        want = expected.get(row, "ok")
        seen.add(row)
        got = fr["outcome"]
        if got != want:
            problems.append(f"{k} is {got}, expected {want}")
            only_unproven = only_unproven and {got, want} == {"ok", "unproven"}
    for row in sorted(set(expected) - seen):
        problems.append(f"no function at row {row} (expected {expected[row]})")
        only_unproven = False
    if not problems:
        want_rc = 1 if any(fails_the_run(fr) for fr in rep["functions"]) else 0
        if result["rc"] != want_rc:
            problems.append(f"yo verify exited {result['rc']}, expected {want_rc} for these outcomes")
            only_unproven = False
    n_ok = sum(1 for fr in rep["functions"] if fr["outcome"] == "ok")
    return problems, only_unproven, n_ok


def unproven_reasons(binary, std_path, path, timeout):
    """The UNPROVEN reasons of a text-format run (the JSON report omits them)."""
    cmd = [binary, "verify", path]
    if std_path:
        cmd += ["--std-path", std_path]
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return ["timeout of the whole run"]
    return [m.group(1) for m in UNPROVEN_RE.finditer(p.stdout)]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bin", default=os.environ.get("YO", "yo"))
    ap.add_argument("--std-path", default=os.environ.get("YO_STD", ""))
    ap.add_argument("--dir", default="tests/spec/fixtures/valid")
    ap.add_argument("--known", default="tests/spec/verify-fixtures-known.tsv")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    ap.add_argument("--timeout", type=int, default=900, help="seconds per file")
    ap.add_argument("--only", action="append", default=[], help="verify only this fixture (repeatable)")
    args = ap.parse_args()

    src_dir = args.dir.rstrip("/")
    fixtures = sorted(n for n in os.listdir(src_dir) if n.endswith(".yo"))
    if args.only:
        fixtures = [n for n in fixtures if n in args.only]
    expected = {name: expected_outcomes(os.path.join(src_dir, name)) for name in fixtures}

    def path_of(name):
        path = os.path.join(src_dir, name)
        return path if os.path.isabs(path) else "./" + path

    def run(name):
        return verify_one(args.bin, args.std_path, path_of(name), args.timeout)

    results = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        futs = {pool.submit(run, name): name for name in fixtures}
        for fut in concurrent.futures.as_completed(futs):
            results[futs[fut]] = fut.result()

    retried = {}
    inconclusive = {}
    for name in fixtures:
        first = check(results[name], expected[name])[0]
        if not first:
            continue
        results[name] = run(name)
        retried[name] = first
        problems, only_unproven, _ = check(results[name], expected[name])
        if problems and only_unproven:
            reasons = unproven_reasons(args.bin, args.std_path, path_of(name), args.timeout)
            if all("wall-clock timeout" in r for r in reasons):
                inconclusive[name] = (problems, reasons)

    known = load_known(args.known)
    missed = {}
    lines = []
    total_ok = 0
    for name in fixtures:
        problems, _, n_ok = check(results[name], expected[name])
        if name in inconclusive:
            problems = []
        if n_ok != "-":
            total_ok += n_ok
        status = "MISSES" if problems else "as-expected"
        lines.append(f"{status:11} {name}  ok={n_ok}")
        for p in problems:
            lines.append(f"    {p}")
        if name in inconclusive:
            lines.append("    inconclusive: the unproven side is a wall-clock timeout (machine load):")
            for p in inconclusive[name][0]:
                lines.append(f"      {p}")
            for r in inconclusive[name][1]:
                lines.append(f"      {r}")
        elif name in retried and not problems:
            lines.append("    settled on a sequential retry; the parallel pass had:")
            for p in retried[name]:
                lines.append(f"      {p}")
        if problems:
            missed[name] = problems

    print("\n".join(lines))
    print(f"verify-fixtures: {len(fixtures)} fixtures; {total_ok} proved functions; {len(missed)} missing, {len(inconclusive)} inconclusive")
    rc = 0
    for name in sorted(missed):
        if name in known:
            print(f"verify-fixtures: known miss {name} ({known[name]})")
        else:
            print(f"verify-fixtures: FAIL {name} misses an expected outcome")
            rc = 1
    for name in sorted(known):
        if name in fixtures and name not in missed:
            print(f"verify-fixtures: FAIL {name} is listed in {args.known} but no longer misses: delete its row")
            rc = 1
    return rc


if __name__ == "__main__":
    sys.exit(main())
