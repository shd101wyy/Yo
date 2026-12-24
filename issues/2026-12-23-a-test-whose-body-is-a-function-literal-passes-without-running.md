# A `test` whose body is a function literal passes without running

**Severity:** S2 — a test that would fail is reported as passed, with no diagnostic.

**Status:** open. **Found:** 2026-12-23 by the `emitter-s1` lane; run on a compiler built from develop.

## Reproducer

```yo
{ assert } :: import("std/assert");
test("a function literal as the body", (fn() -> unit)(assert(false, "never reached")));
test(
  "a function literal with the task's Io",
  (fn(io : Io) -> unit)({
    assert(false, "never reached");
  })
);
```

`yo test` prints:

```
  ✓ a function literal as the body
  ✓ a function literal with the task's Io
2 passed
```

Both must fail, or the file must be rejected. The body of a `test` is a block (`test("…", { … })`), which has `io` in scope.
Nobody calls a function value written there, so its statements never run. No test in the tree is written this way (searched
2026-12-23).

## Cause

Not read in the source. By the output, the runner evaluates the second argument as an expression and discards the value.

## Fix direction

Reject a `test` body whose type is a function, with a diagnostic that says to write a block.
