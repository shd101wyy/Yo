# `yo unsafe-report` files many C calls, and all pointer arithmetic, under `other`

**Severity:** S3 — the report's inventory understates the C calls and says `arith: 0` for code that does pointer arithmetic, so an auditor who reads the classes looks at the wrong places. Every site is still listed.

**Found**: 2026-12-31, writing the example of `docs/en-US/MEMORY_SAFETY.md`.

## Reproducer

```yo
{ memcpy : c_memcpy } :: c_include("<string.h>", memcpy : (fn(d : *void, s : *void, n : usize) -> *void));
{ memset } :: import("std/libc/string");

copy :: (fn(d : *void, s : *void, n : usize) -> unit)({
  _ := unsafe(c_memcpy(d, s, n));
});
clear :: (fn(d : *void, n : usize) -> unit)({
  _ := unsafe(memset(d, int(0), n));
});
step :: (fn(p : *u8) -> *u8)(unsafe(p.add(usize(1))));
export(copy, clear, step);
```

`yo unsafe-report <dir with this file>` counts the three sites as `other: 3`, with
`extern-call: 0` and `arith: 0`, and prints no "Top extern callees".
`yo unsafe-report ./std` (0.2.97) prints `arith: 0` and `other: 1495` of 2,972 sites.

## Root cause

`src/unsafe-report.yo` works on the text:

- `_harvest_extern_c_fns` collects the names declared in the scanned files, and
  `_classify_unsafe_body` compares the called name with them. A renamed function
  (`{ memcpy : c_memcpy }`) is called by a name that is not in the set, and a function
  that comes from `std/libc` is not in it unless std itself is scanned.
- The `arith` class looks for `&+`, `&-` and `&/`, which are not operators of the language. Pointer
  arithmetic is `p.add(n)`, `p.sub(n)` and `p.offset_from(q)`.

## Fix

Not written. The names have to include the local name of a renamed member and the names that
an import takes from `std/libc`, and `arith` has to look for the three methods. A cli-case with
the reproducer above holds the counts.
