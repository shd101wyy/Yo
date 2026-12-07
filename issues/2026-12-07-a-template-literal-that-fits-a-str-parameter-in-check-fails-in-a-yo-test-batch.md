# A template literal that fits a `&str` parameter in `yo check` fails to compile in a `yo test` batch

**Severity:** S3 — a test file that passes `yo check` does not run under `yo test`: every test in the batch reports "the batch failed to compile; this test did not run" (E0601 `"String" and "str"`), pointing at a generated file rather than at the test's own line.

Filed 2026-12-07 by the v0.2.85 coordinator, on `std/heap/logging.test.yo` in the round-A union (its four `_row(...)` calls now pass plain string literals). Present in the v0.2.84 seed; reproduced with it.

## Symptom

```text
error[E0601]: Cannot unify incompatible types: "String" and "str"
  --> tmp/tl/.yo_selftest_batch_3099857_1_0.yo:10:58
yo: error: test: tmp/tl/tl.test.yo — 0 of 1 tests in this batch ran: the batch failed to compile (exit != 0).
```

`yo check` on the same file ends with `— evaluator OK`.

## Reproducer

```yo
{ assert } :: import("std/assert");

_is :: (fn(s : &str) -> bool)((s == "heap"));

test("a template literal at a &str parameter", {
  assert(_is(`heap`));
});
```

`yo check tl.test.yo` passes; `yo test tl.test.yo` prints the symptom. With a plain literal (`_is("heap")`) both pass.

## Root cause

`yo test` writes each test body into a batch module from its parsed tree, and a template literal is written out as the call it desugars to: the batch holds `assert(_is(("heap".to_string)()))`. That expression is a `String` value, and a `String` does not fit a `&str` parameter (P-2: a `String` lends its text with `s.as_str()`), so the batch fails to compile. In the original file the template literal *node* is accepted at the parameter, so `check` and the evaluator see no error. The two commands therefore judge two different programs.

## What would fix it

Either the batch keeps the template literal as it was written (print a template literal node as the literal), or the evaluator stops accepting a template literal where only `&str` fits, so that `check` reports what the batch will report. The first keeps today's accepted programs working.

## Workaround

Pass a plain string literal, or spell the conversion (`\`heap\`.as_str()`).
