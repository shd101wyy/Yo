#!/usr/bin/env python3
"""std's collections against a model: random steps, the same ones in Yo and in Python.

`scripts/std-collections-fuzz.yo` makes random steps on a `HashMap`, a `BTreeMap`,
an `OrderedMap`, a `Deque`, a `PriorityQueue` and an `ArrayList`, and prints after
each one what the call gave and what the collection holds. This script makes the
same steps (both draw from one generator) on Python's dict and list and compares
the lines. The program is built with AddressSanitizer.

    scripts/std-collections-fuzz.py --yo <yo> --seeds 300

A seed is 1400 steps. Exit code 1 when a line differs or the program fails.
A new method of a collection gets a step in both files.
"""

import argparse
import os
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NONE = "-"


class Random:
    """`Lcg` of the Yo program."""

    def __init__(self, seed):
        self.state = seed

    def next(self, n):
        self.state = (self.state * 6364136223846793005 + 1442695040888963407) & (2**64 - 1)
        return (self.state >> 33) % n


def key(n):
    return f"k{n}"


def text(v):
    return NONE if v is None else str(v).lower() if isinstance(v, bool) else str(v)


def shown(items):
    return "".join(f"{item}," for item in items)


def hash_map(rng, op, m):
    k, v = key(rng.next(40)), rng.next(1000)
    result = "x"
    if op < 4:
        result = text(m.get(k))
        m[k] = v
    elif op < 7:
        result = text(m.pop(k, None))
    elif op == 7:
        result = text(m.get(k))
    elif op == 8:
        m[k] = m.get(k, v) + 1
        result = str(m[k])
    elif op == 9 and v < 60:
        m.clear()
        result = "clear"
    elif op == 9:
        result = text(k in m)
    elif op == 10 and v < 300:
        for dropped in [a for a, b in m.items() if b % 3 == 0]:
            del m[dropped]
        result = "retain"
    elif op == 11:
        result = "set" if k in m else NONE
        if k in m:
            m[k] = v
    return result, str(sum(len(a) * 1000 + b for a, b in m.items()))


def btree_map(rng, op, m):
    k, v = key(rng.next(40)), rng.next(1000)
    result = "x"
    if op < 4:
        result = text(m.get(k))
        m[k] = v
    elif op < 6:
        result = text(m.pop(k, None))
    elif op == 7:
        result = text(m.get(k))
    elif op in (6, 8, 9, 11):
        if m:
            at = min(m) if op in (6, 9) else max(m)
            result = f"{at}={m[at]}"
            if op in (6, 8):
                del m[at]
        else:
            result = NONE
    elif v < 300:
        for dropped in [a for a, b in m.items() if b % 3 == 0]:
            del m[dropped]
        result = "retain"
    return result, shown(f"{a}:{m[a]}" for a in sorted(m))


def ordered_map(rng, op, m):
    """`m` is a list of [key, value]."""
    k, v = rng.next(30), rng.next(1000)
    at = next((i for i, entry in enumerate(m) if entry[0] == k), None)
    result = NONE
    if op < 4:
        if at is None:
            m.append([k, key(v)])
        else:
            result, m[at][1] = m[at][1], key(v)
    elif op == 9:
        result = text(at)
    elif op == 10 and v < 60:
        m.clear()
        result = "clear"
    elif op == 10:
        result = f"{m[k][0]}={m[k][1]}" if k < len(m) else NONE
    elif at is not None:
        result = m[at][1]
        if op < 6:
            del m[at]
        elif op < 8:
            last = m.pop()
            if at < len(m):
                m[at] = last
        elif op == 11:
            m[at][1] = key(v)
            result = "set"
    return result, shown(f"{a}:{b}" for a, b in m)


def deque(rng, op, m):
    k, v = rng.next(12), rng.next(1000)
    result = NONE
    if op < 3:
        m.append(key(v))
        result = "pb"
    elif op < 6:
        m.insert(0, key(v))
        result = "pf"
    elif op < 10:
        if m:
            result = m.pop(0 if op < 8 else -1)
    elif op == 10:
        if k < len(m):
            result = m[k]
    elif op == 11:
        result = "x"
        if k < len(m):
            m[0], m[k] = m[k], m[0]
            result = "swap"
    elif op == 12 and v < 300:
        del m[k:]
        result = "trunc"
    elif op == 12:
        result = text(key(v) in m)
    elif v < 400:
        m[:] = [x for x in m if len(x) % 2 == 0]
        result = "retain"
    elif m:
        result = m[-1]
    return result, shown(m)


def priority_queue(rng, op, m):
    v = rng.next(200)
    if op < 2:
        m.append(v)
        return "push", None
    if not m:
        return NONE, None
    result = max(m)
    if op < 4:
        m.remove(result)
    return str(result), None


def array_list(rng, op, m):
    k, v = rng.next(12), rng.next(30)
    result = "x"
    if op < 4:
        m.append(v)
        result = "push"
    elif op == 4 and k <= len(m):
        m.insert(k, v)
        result = "ins"
    elif op == 5 and k < len(m):
        result = str(m.pop(k))
    elif op == 6 and k < len(m):
        result = str(m[k])
        last = m.pop()
        if k < len(m):
            m[k] = last
    elif op == 7:
        result = str(m.pop()) if m else NONE
    elif op == 8:
        m.reverse()
        result = "rev"
    elif op == 9:
        m.sort()
        result = "sort true"
    elif op == 10:
        m[:] = [x for i, x in enumerate(m) if i == 0 or m[i - 1] != x]
        result = "dedup"
    elif op == 11:
        result = str(m.index(v)) if v in m else NONE
    elif op == 12 and k <= len(m):
        m[k:] = m[k:][::-1]
        result = "split 0"
    elif op == 13:
        m[:] = [x for x in m if x % 4 != 1]
        result = "retain"
    elif op == 14 and v < 8:
        m[:] = m[:k] + [v] * (k - len(m))
        result = "resize"
    elif op == 15:
        m.sort(key=lambda x: -(x % 7))
        result = "sortby"
    return result, shown(m)


# The letter of its lines, the steps of one seed, how many operations, the model
# and what it starts from: the order of `main` in the Yo program.
MODELS = [
    ("H", 300, 12, hash_map, dict),
    ("B", 200, 12, btree_map, dict),
    ("O", 200, 12, ordered_map, list),
    ("D", 200, 14, deque, list),
    ("Q", 200, 5, priority_queue, list),
    ("L", 300, 16, array_list, list),
]


def expected(seeds):
    for seed in range(1, seeds + 1):
        for letter, steps, operations, model, empty in MODELS:
            rng, m = Random(seed), empty()
            for i in range(steps):
                op = rng.next(operations)
                result, holds = model(rng, op, m)
                yield f"{letter}{i} {op} {result} {len(m)}" + ("" if holds is None else f" {holds}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--yo", required=True, help="the compiler to test")
    parser.add_argument("--std-path", default=os.path.join(REPO, "std"))
    parser.add_argument("--seeds", type=int, default=50)
    args = parser.parse_args()
    std = os.path.abspath(args.std_path)
    with open(os.path.join(REPO, "scripts", "std-collections-fuzz.yo")) as f:
        program = f.read().replace("u64(SEEDS)", f"u64({args.seeds + 1})")
    with tempfile.TemporaryDirectory() as directory:
        source, binary = os.path.join(directory, "collections.yo"), os.path.join(directory, "collections")
        with open(source, "w") as f:
            f.write(program)
        command = [os.path.abspath(args.yo), "compile", source, "--std-path", std, "--sanitize", "address", "-o", binary]
        built = subprocess.run(command, capture_output=True, text=True, env=dict(os.environ, YO_STD=std))
        if built.returncode != 0:
            sys.exit(f"the program does not build:\n{(built.stdout + built.stderr)[-4000:]}")
        ran = subprocess.run([binary], capture_output=True, text=True)
    got, want = ran.stdout.splitlines(), list(expected(args.seeds))
    differ = [(i, w, got[i] if i < len(got) else "(nothing)") for i, w in enumerate(want) if i >= len(got) or got[i] != w]
    for i, w, g in differ[:3]:
        print(f"line {i + 1}\n  want {w[:300]}\n  got  {g[:300]}")
    if ran.returncode != 0:
        print(f"the program ended with {ran.returncode}: {ran.stderr[:2000]}")
    print(f"{len(want)} steps, {len(differ)} differ")
    return 1 if differ or ran.returncode != 0 else 0


if __name__ == "__main__":
    sys.exit(main())
