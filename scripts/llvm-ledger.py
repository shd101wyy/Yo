#!/usr/bin/env python3
"""llvm-ledger.py <directory> [--none-left]

What the LLVM printer left to C, by reason (plans/backlog/LLVM_BACKEND.md §7.5), from the `YO_EMIT_REPORT=1` lines in
every `*.log` below the directory. A log directly in it is one of its own programs; the logs of a subdirectory are a
platform, and each platform gets its table. --none-left: exit 1 when a function was left, or when a platform has no
program at all.
"""

import collections
import pathlib
import re
import sys

# The rows of the plan's table: the first pattern that a report's line has, else the reason it gives.
ROWS = [
    (r'^suspend|not laid out yet|run time.s (gen-|coro-)|_fut_t$|pass differently$', 'it suspends, or starts or returns what suspends'),
    (r'is open$', 'a type variable is open'),
    (r'laid out by', 'a type that a C header or the run time lays out'),
    (r'a panic with a \*\(u8\)', 'a panic whose message is a `*(u8)`'),
    (r'^dyn', 'a trait object: its count, its payload, its size'),
    (r'^unlowered', 'its body was not lowered'),
    (r'^asm', 'an `asm`'),
    (r'^abi: \S+ returns ', 'its C result is not what its signature says'),
]


def ledger(logs):
    printed = total = programs = 0
    why, detail = collections.Counter(), collections.defaultdict(collections.Counter)
    for log in logs:
        for line in open(log, errors='replace'):
            if m := re.search(r'\[emit\] llvm: printed (\d+) of (\d+)$', line):
                printed, total, programs = printed + int(m[1]), total + int(m[2]), programs + 1
            elif m := re.search(r'\[emit\] llvm: left (\S+): .*?: (\w+: .*)', line):
                row = next((name for pattern, name in ROWS if re.search(pattern, m[2])), 'another reason')
                why[row] += 1
                detail[row][re.sub(r'yo_id_\w+|__yo_fs_\w+', '<function>', m[2])[:100] + ', first at ' + m[1]] += 1
    print(f'{printed} of {total} functions printed, in {programs} programs')
    for reason, n in why.most_common():
        print(f'{n:6} {reason}')
        for text, k in detail[reason].most_common(8):
            print(f'         {k:6} {text}')
    return programs, sum(why.values())


def main():
    top = pathlib.Path(sys.argv[1])
    places = [d for d in sorted(top.iterdir()) if d.is_dir() and any(d.rglob('*.log'))]
    bad = 0
    for place in places or [top]:
        if places:
            print(f'\n{place.name}')
        programs, left = ledger(sorted(place.rglob('*.log') if places else place.glob('*.log')))
        bad += left > 0 or programs == 0
    return 1 if bad and '--none-left' in sys.argv[2:] else 0


sys.exit(main())
