# A DAG through type arguments or tuple fields is exponential in `yo check`

**Severity:** S3 — a slow compile on a shape no known program has; v0.2.92 does the same

**2026-12-31:** still there. with yo-b1c (961fe83f18) depth 22 checks in 11 s when the type is only exported; with a function that takes `&S22` it did not finish in 200 s (depth 16: 9 s).

**Status: OPEN.** Found 2026-12-24, beside `fixed/2026-12-24-a-struct-dag-hangs-check-once-the-program-has-a-borrow-capture.md`.

## Reproducer

```yo
P :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
S0 :: struct(x : i32);
S1 :: P(S0, S0);
S2 :: P(S1, S1);
S3 :: P(S2, S2);
```

and so on. `yo check` with v0.2.92 takes 6 s at depth 16, 10 s at 22 and 20 s at 24 (6 s of each is the prelude); v0.2.93 takes the same. `S1 :: Tuple(S0, S0);` and so on takes 6, 11 and 19 s.

## Root cause

A type's name and its key spell the type arguments (or the tuple's fields) in full, so the text itself doubles per level: `P(P(S0, S0), P(S0, S0))`. The walks that descend type arguments visit once per path as well, but the text comes first.

## Fix

Name a type argument by its instance id in keys, and render a deep name only for a diagnostic, with a limit. The walks then need `first_type_visit` (`src/types/utils.yo`), as the walks over fields have.
