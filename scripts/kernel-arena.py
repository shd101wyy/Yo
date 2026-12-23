#!/usr/bin/env python3
"""The gate of `yo kernel check` (PROOF_KERNEL K2): the Lean Kernel Arena's suite.

Runs the kernel over every export of the pinned suite. An export under `good/`
must be accepted (exit code 0) and one under `bad/` refused (exit code 1). Exit
code 2 is "not judged", and with a crash and a timeout it is a failure on either
side: a kernel that does not answer has not refused anything. So is exit code 3,
"accepted in part": no export of the suite has an `unsafe` or `partial`
declaration, and one that has would be printed here by its name.

    python3 -I scripts/kernel-arena.py --bin <yo> [--suite <tarball> | --upstream]
                                       [--jobs N] [--timeout S] [--only REGEX] [--report FILE]

Without `--suite` the tarball is downloaded from `COPY`, a copy that does not
move: the arena publishes its suite under one name and replaces it. Its sha256
must be the pinned one (exit code 3 otherwise), and it is only read as data. The
copy leaves out eleven speed tests that transcribe a paper's examples; its
ATTRIBUTION.txt names them, and `tests/internal/kernel-native.test.yo` has tests of
its own for what they measure.

`--upstream` is the nightly job's: it judges the arena's own file as it is that
day, so an invalid proof added there is met within a day.

`KNOWN` names the exports that do not get their verdict yet. One that starts to
get it fails the run too, so the list only shrinks.
"""
import argparse
import concurrent.futures
import hashlib
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request

COPY = "https://github.com/shd101wyy/Yo/releases/download/kernel-arena-2026-12-21/lean-arena-tests-subset.tar.gz"
UPSTREAM = "https://arena.lean-lang.org/lean-arena-tests.tar.gz"
SHA256 = "3e019cf7f2d10e25c151650610d3c63e6cacb1123df8dac0531e6a82cf246153"
GOOD, BAD = 239, 216
KNOWN = set()
VERDICTS = {0: "accepted", 1: "refused", 2: "not judged", 3: "accepted in part"}


def fetch(url):
    for attempt in (1, 2, 3):
        try:
            with urllib.request.urlopen(url, timeout=300) as r:
                return r.read()
        except OSError as e:
            print(f"attempt {attempt}: cannot fetch {url}: {e}", file=sys.stderr)
            time.sleep(10 * attempt)
    sys.exit(3)


def load(a):
    """The suite's tarball: the pinned one, or with `--upstream` the arena's."""
    if a.suite:
        with open(a.suite, "rb") as f:
            data = f.read()
    else:
        data = fetch(UPSTREAM if a.upstream else COPY)
    got = hashlib.sha256(data).hexdigest()
    if got != SHA256 and not a.upstream:
        print(f"{a.suite or COPY} is not the pinned suite: sha256 {got}, expected {SHA256}. "
              "Nothing was judged.", file=sys.stderr)
        sys.exit(3)
    return data


def judge(binary, root, name, timeout):
    start = time.monotonic()
    try:
        p = subprocess.run([binary, "kernel", "check", os.path.join(root, name)], stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=timeout, check=False)
        text = p.stdout.decode("utf-8", "replace").strip().replace("\n", " | ").replace(root + os.sep, "")
        # The kernel says its verdict as well: exit code 1 alone may be any error of `yo`.
        verdict = VERDICTS.get(p.returncode, "crashed")
        if not text.startswith(verdict + ":"):
            verdict = f"no verdict (exit code {p.returncode})"
    except subprocess.TimeoutExpired:
        verdict, text = "timeout", ""
    return name, verdict, time.monotonic() - start, text


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True)
    source = ap.add_mutually_exclusive_group()
    source.add_argument("--suite")
    source.add_argument("--upstream", action="store_true")
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--timeout", type=float, default=900)
    ap.add_argument("--only")
    ap.add_argument("--report")
    a = ap.parse_args()
    data = load(a)
    with tempfile.TemporaryDirectory(prefix="yo-kernel-arena-") as root:
        archive = os.path.join(root, "suite.tar.gz")
        with open(archive, "wb") as f:
            f.write(data)
        suite = os.path.join(root, "suite")
        os.mkdir(suite)
        with tarfile.open(archive) as t:
            t.extractall(suite, filter="data")
        names = sorted(os.path.relpath(os.path.join(d, f), suite) for d, _, fs in os.walk(suite) for f in fs
                       if f.endswith(".ndjson"))
        count = {k: sum(n.startswith(k + "/") for n in names) for k in ("good", "bad")}
        # A new suite may have grown. Its two directories must still be the only
        # ones: a file in neither has no expected verdict.
        if sum(count.values()) != len(names) or not all(count.values()) or (
                not a.upstream and count != {"good": GOOD, "bad": BAD}):
            print(f"the suite holds {count} of {len(names)} exports, expected {GOOD} good and {BAD} bad", file=sys.stderr)
            return 3
        if a.upstream:
            print(f"the arena's suite today: {count}, sha256 {hashlib.sha256(data).hexdigest()}", flush=True)
        if a.only:
            names = [n for n in names if re.search(a.only, n)]
        wrong, rows = [], []
        with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
            binary = os.path.abspath(a.bin)
            for name, verdict, secs, text in pool.map(lambda n: judge(binary, suite, n, a.timeout), names):
                rows.append(f"{name}\t{verdict}\t{secs:.1f}\t{text}")
                right = verdict == ("accepted" if name.startswith("good/") else "refused")
                if right == (name in KNOWN):
                    wrong.append(f"{name}: {verdict}{' (remove it from KNOWN)' if right else ''} {text}")
        if a.report:
            with open(a.report, "w", encoding="utf-8") as f:
                f.write("\n".join(rows) + "\n")
    known = sum(n in KNOWN for n in names)
    print(f"{len(names) - len(wrong) - known} of {len(names)} exports got their verdict; {known} known not to; {len(wrong)} wrong")
    print("\n".join(wrong))
    return 1 if wrong or not names else 0


if __name__ == "__main__":
    sys.exit(main())
