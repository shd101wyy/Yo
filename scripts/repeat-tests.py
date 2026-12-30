#!/usr/bin/env python3
"""Run tests many times, to see a failure that comes once in a while (threads, async, timing).

  python3 -I scripts/repeat-tests.py <yo> [--times N] [--jobs J] [--out DIR] <file> … [-- <options of `yo test`>]

`yo test --together` builds one binary of the files and runs it once. The binary is kept, and each of its tests is
then run N times in a process of its own, J files at once. More jobs than processors is on purpose: it moves the
threads against each other. The tests of ONE file follow each other, N rounds in the order of the file: two of them may
want the same port or path, and one may clean up after the one before. The environment reaches the build, so
`YO_BACKEND=auto` repeats what the LLVM backend made.

EXIT: 0 when every run ended with 0, 1 when one did not (its output is in DIR), 2 when nothing was built.
"""

import argparse
import concurrent.futures
import glob
import os
import subprocess
import sys

OVER = b"names no "  # what the binary says to a part or a test that it does not have


def run(binary, part, index, limit):
    env = dict(os.environ, YO_TEST_PART=str(part), YO_TEST_INDEX=str(index))
    try:
        r = subprocess.run([binary], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=limit)
        return r.returncode, r.stdout
    except subprocess.TimeoutExpired as e:
        return "timeout", e.stdout or b""


def main():
    argv = sys.argv[1:]
    passed_on = argv[argv.index("--") + 1 :] if "--" in argv else []
    argv = argv[: argv.index("--")] if "--" in argv else argv
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("yo")
    p.add_argument("files", nargs="+")
    p.add_argument("--times", type=int, default=50)
    p.add_argument("--jobs", type=int, default=4 * (os.cpu_count() or 1))
    p.add_argument("--timeout", type=float, default=120)
    p.add_argument("--out", default="repeat-tests")
    a = p.parse_args(argv)
    os.makedirs(a.out, exist_ok=True)
    os.environ.setdefault("ASAN_OPTIONS", "detect_leaks=0")
    kept = {os.path.join(os.path.dirname(f), ".yo_selftest_batch_*") for f in a.files}
    found = lambda: {x for k in kept for x in glob.glob(k)}
    before = found()
    build = subprocess.run([a.yo, "test", *a.files, "--together", *passed_on], env=dict(os.environ, YO_KEEP_BATCH="1"))
    made = found() - before
    binaries = [x for x in made if x.endswith((".bin", ".exe")) and os.access(x, os.X_OK)]
    if len(binaries) != 1:
        print(f"repeat-tests: yo test ended with {build.returncode} and left {len(binaries)} binaries")
        return 2
    binary = os.path.abspath(binaries[0])

    def repeat(part):
        # The tests are counted by asking for one after the other.
        tests = 0
        while OVER not in run(binary, part, tests, a.timeout)[1]:
            tests += 1
        bad = {}
        for n in range(a.times):
            for index in range(tests):
                code, text = run(binary, part, index, a.timeout)
                if code != 0:
                    name = os.path.join(a.out, f"part{part}-test{index}-run{n}.log")
                    with open(name, "wb") as f:
                        f.write(text)
                    bad.setdefault(index, []).append((code, name))
        return part, tests, bad

    red = tests = 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        for part, count, bad in pool.map(repeat, range(len(a.files))):
            tests += count
            for index, runs in bad.items():
                red += 1
                print(f"test {index} of part {part}: {len(runs)} of {a.times} runs failed, the first: rc {runs[0][0]}, {runs[0][1]}")
    print(f"repeat-tests: {tests} tests of {len(a.files)} files, {a.times} runs each, {red} tests failed")
    for x in made:
        os.remove(x)
    return 1 if red or build.returncode or not tests else 0


sys.exit(main())
