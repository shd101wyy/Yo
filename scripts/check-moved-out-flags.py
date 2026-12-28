#!/usr/bin/env python3
"""Checks in the C of a program that a task's "moved out" flags guard their own locals.

The C that drops a suspended task's locals reads, for each one,

    if (!(sm->__yo_mv_<local>)) {
      <drop>(&(sm-><local>));

and compiles as well when the two names differ, if both exist: an aborted task then
drops one local twice and another never. Both names hold the number of a temporary, so
this is what goes wrong when two parts of the C are numbered apart.

  python3 -I scripts/check-moved-out-flags.py <file.c>...

The status is 1 when a pair differs. A file with no flag passes; the counts are printed.
"""

import re
import sys

GUARD = re.compile(r"if \(!\(?sm->__yo_mv_(var_\w+)\)?\) \{?\s*([^\n]*)")
LOCAL = re.compile(r"sm->(var_\w+)")

failed = False
for path in sys.argv[1:] or sys.exit(__doc__):
    with open(path, encoding="utf-8", errors="replace") as f:
        pairs = [(m[1], LOCAL.search(m[2])) for m in GUARD.finditer(f.read())]
    wrong = [(flag, local[1]) for flag, local in pairs if local and local[1] != flag]
    print(f"{path}: {len(pairs)} flags, {len(wrong)} beside another local")
    for flag, local in wrong[:10]:
        print(f"  the flag of {flag}\n  guards      {local}")
    failed = failed or bool(wrong)
sys.exit(failed)
