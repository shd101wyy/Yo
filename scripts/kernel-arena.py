#!/usr/bin/env python3
"""The gate of `yo kernel check` (PROOF_KERNEL K2): the Lean Kernel Arena's suite.

Runs the kernel over every export of the pinned suite. An export under `good/`
must be accepted (exit code 0) and one under `bad/` refused (exit code 1). Exit
code 2 is "not judged", and with a crash and a timeout it is a failure on either
side: a kernel that does not answer has not refused anything. So is exit code 3,
"accepted in part": no export of the suite has an `unsafe` or `partial`
declaration, and one that has would be printed here by its name.

    python3 -I scripts/kernel-arena.py --bin <yo> [--suite <tarball>] [--jobs N]
                                       [--timeout S] [--only REGEX] [--report FILE]

Without `--suite` the tarball is downloaded. Either way its sha256 must be the
pinned one, and it is only read as data. The arena publishes its suite under one
name and replaces it, so a download that differs from the pin (exit code 3) says
that the arena has moved, not that the kernel is wrong.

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

URL = "https://arena.lean-lang.org/lean-arena-tests.tar.gz"
SHA256 = "c409eb8119054fc76bf4bd2606f20fc73f775c7c2a560e8783a2836644555d8f"
GOOD, BAD = 248, 218
KNOWN = {
    # Products of 600,000-bit numbers through `Nat.land` and `Nat.xor`, which the
    # kernel unfolds instead of computing.
    "good/perf/gf3-matrix-product.ndjson",
}
VERDICTS = {0: "accepted", 1: "refused", 2: "not judged", 3: "accepted in part"}


def load(path):
    if path is None:
        with urllib.request.urlopen(URL, timeout=300) as r:
            data = r.read()
    else:
        with open(path, "rb") as f:
            data = f.read()
    got = hashlib.sha256(data).hexdigest()
    if got != SHA256:
        print(f"the suite is not the pinned one: sha256 {got}, expected {SHA256}", file=sys.stderr)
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
    ap.add_argument("--suite")
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--timeout", type=float, default=900)
    ap.add_argument("--only")
    ap.add_argument("--report")
    a = ap.parse_args()
    data = load(a.suite)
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
        if count != {"good": GOOD, "bad": BAD} or len(names) != GOOD + BAD:
            print(f"the suite holds {count}, expected {GOOD} good and {BAD} bad", file=sys.stderr)
            return 3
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
