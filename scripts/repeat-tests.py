#!/usr/bin/env python3
"""Run tests many times, to see a failure that comes once in a while (threads, async, timing).

  python3 -I scripts/repeat-tests.py <yo> [--times N] [--jobs J] [--out DIR] <file> … [-- <options of `yo test`>]

`yo test --together` builds one binary of the files and runs it once. The binary is kept, and each of its tests is
then run N times in a process of its own, J tests at once. More jobs than processors is on purpose: it moves the
threads against each other. The runs of ONE test follow each other, because two of the same test may want the same
port or file. The environment reaches the build, so `YO_BACKEND=auto` repeats what the LLVM backend made.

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
    # The tests are counted by asking for one after the other.
    tests = []
    for part in range(len(a.files)):
        index = 0
        while OVER not in run(binary, part, index, a.timeout)[1]:
            tests.append((part, index))
            index += 1

    def repeat(test):
        bad = []
        for n in range(a.times):
            code, text = run(binary, *test, a.timeout)
            if code != 0:
                name = os.path.join(a.out, f"part{test[0]}-test{test[1]}-run{n}.log")
                with open(name, "wb") as f:
                    f.write(text)
                bad.append((n, code, name))
        return test, bad

    red = 0
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        for (part, index), bad in pool.map(repeat, tests):
            if bad:
                red += 1
                print(f"test {index} of part {part}: {len(bad)} of {a.times} runs failed, the first: rc {bad[0][1]}, {bad[0][2]}")
    print(f"repeat-tests: {len(tests)} tests of {len(a.files)} files, {a.times} runs each, {red} tests failed")
    for x in made:
        os.remove(x)
    return 1 if red or build.returncode or not tests else 0


sys.exit(main())
