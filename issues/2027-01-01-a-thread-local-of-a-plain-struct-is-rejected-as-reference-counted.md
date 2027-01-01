# A `thread_local` of a plain struct is rejected as a "reference-counted type"

**Severity:** S2 — a valid declaration is rejected, and the message names a reason that does not hold; `derive(S, Copy, Clone)` is the workaround.

Found 2027-01-01 by the docs sweep (THREAD_SAFETY.md), with the v0.3.0 docs-base compiler (5cfecd1a64).

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: struct(n : i32);
thread_local(mut(st)) := S(n : i32(0));
main :: (fn() -> unit)({
  st.n = i32(3);
  k := st.n;
  println(`${k}`);
});
export(main);
```

```text
error: A thread-local cannot hold a reference-counted type, and "st" has type S. A thread's instance is released when the thread exits, and the C11 thread-local storage a thread-local lowers to has no hook to run that release — so the value would leak once per thread. Use a reference-counted value owned by the caller and passed in, or a plain (non-RC) type here.
```

With `derive(S, Copy, Clone);` after the struct, the program prints `3`.

## Cause

`src/evaluator/exprs/initialization-assignment.yo` (and the twin in `assignment.yo`) asks `type_needs_drop`. Since a
struct without `Copy` is move-only, that predicate answers `true` for plain data too; its own comment in
`src/types/utils.yo` says so and names the predicate that asks for something to release,
`type_contains_rc_cell_or_move_only`.

## Fix

Ask `type_contains_rc_cell_or_move_only` at both sites. The message should say "a value that has to be dropped", because
an `ArrayList` is refused for the same reason and is not reference-counted.
