# A type nested a hundred levels deep takes minutes to check

**Severity:** S3 — no wrong result; a program with such a type looks as if the compiler hung.

**Found:** 2026-12-28, by the lane `v0296/checker-gaps`, at the limit of a compile-time recursion over a type. **Status:** OPEN.

## Reproducer

```yo
_ct_n :: (fn(comptime(T) : Type, comptime(n) : usize) -> comptime(Type))(cond((n == usize(0)) => T, true => _ct_n(Option(T), n - usize(1))));
X :: _ct_n(i32, usize(64));
```

CPU time of `yo check`, without the 8 seconds that the prelude takes on the same machine:

| levels of `Option` | seconds |
| --- | --- |
| 32 | 2 |
| 48 | 5 |
| 64 | 13 |
| 128 | 340 |

Twice the levels cost 26 times the time.

## Cause

Not proven by a profile with names. Samples of the stack at 100 levels are all in two functions that call themselves once for each level of a type. The memo of
the compile-time calls (`_cfc_entry_matches`, `src/evaluator/calls/comptime-fn.yo`) compares the new type with the argument
of every call before it, and `_ctfe_types_era_equal` compares two instances of `Option` first by their fields, then by
their arguments, then once more as a whole, down to the first level at which they differ.

`COMPTIME_TYPE_CALL_DEPTH_LIMIT` is 64 because of this; it could be 128, the limit of a generic function's specializations.
