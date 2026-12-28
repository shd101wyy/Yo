# `yo check --report` lists a definition that `comptime_expect_error` rejected

**Severity:** S3 — the report counts a check of a function that is not in the program, and
`scripts/report-fixtures.sh` fails on `develop` (one row more than `tests/spec/report-fixtures.golden` has). The `lean` leg of CI's
`verify` job runs it; no run of develop had finished since #2857 when this was written.

**Found:** 2026-12-28, on `develop` `164ec72da7`. v0.2.95 does not have it.

## Reproducer

`tests/spec/fixtures/valid/cee-rejected-definition-is-not-a-task.yo`, whose head says that `alongside` is the only report:

```yo
{ FixedBufferAllocator } :: import("std/heap/fixed-buffer");
comptime_expect_error(
  _write_after_last_use :: (fn() -> unit)({
    mut(buf) := Array(u8, 64).fill(u8(0));
    fba := FixedBufferAllocator.new(&mut buf.*);
    _a := fba.allocator();
    buf(usize(0)) = u8(9);
  }),
  "with `&mut` and is still live"
);
alongside :: (fn(x : i32) -> i32)(x);
export(alongside);
```

`yo check --report` on it:

```text
tests/spec/fixtures/valid/cee-rejected-definition-is-not-a-task.yo:14:5: _write_after_last_use: bounds: proved
```

A definition that the type checker rejects is not listed, only one that the borrow checker rejects.

## Root cause

A rejected definition leaves the program by `mark_fn_unemittable`, which the definition-time trial calls when the body does
not evaluate (`src/evaluator/calls/function-type.yo`). Since the loan-facts pass is the borrow checker (#2857), a body with
only a borrow error evaluates: `evaluate_comptime_expect_error`
(`src/evaluator/builtins/comptime-expect-error.yo`) asks `loan_argument_end` after the argument and turns its answer into
the expected error, and nothing marks the function. So its lowered body stays, and the prover reads it.

## Fix direction

When `loan_argument_end` returns an error, mark each function literal of the argument as unemittable. Then record nothing:
the golden is right as it is. Check at the same time whether the C of such a function is emitted.
