# A definition rejected inside `comptime_expect_error` is a verification task, and `load-error` fails the run

**Severity:** S2 — after Q14 an unproved `decreases`: once `load-error` fails the run, `yo verify ./std` reports
12 failing functions in std's `heap/fixed-buffer.test.yo`, `heap/stack-fallback.test.yo` and `heap/tlsf.test.yo` (and
`tests/closure.test.yo` reports 4), all of them functions inside `comptime_expect_error(...)` snippets that a test
expects to be rejected. The functions are dead code (`mark_fn_unemittable`) and must not be verification tasks at all.

- Filed: 2026-12-18, by the `v91-s6a` lane, from the S6a whole-tree census with Q14 (`load-error`).
- Status: FIXED on `v0291/s6a`.

## Reproducer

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
```

`yo-m1 verify ./tmp/cee-task.yo --std-path ./std` (the tree's stage 1, after Q14):

```text
  load     fn@tmp/cee-task.yo:2 [verify+] — the body did not load, so nothing runs it: body's definition-time evaluation failed (swallowed at load): error[E0911]: Cannot read `buf` here: ...
yo: error: verify: 1 function(s) not verified (0 refuted) — see the report above
```

The same function was `outside-subset` on `yo-p7` (before Q14) and passed.

## Root cause

A function literal registers its verification task (`register_verify_task`, `src/evaluator/calls/function-type.yo`)
before its definition-time body trial runs. A `comptime_expect_error` argument is evaluated in propagate mode: the
trial swallows the expected error, `record_verify_task_def_eval_failure` records it, and the literal is marked
unemittable (`mark_fn_unemittable`, `function-type.yo:2225`) because the rejected definition is not emitted. The
task and its failure record stay in the registries, however, so the verifier walks the dead definition like any
other task. Before Q14 it was `outside-subset` (no contract) and passed silently; Q14's `load-error` makes it a
failure, so any `yo verify` on a module or directory that holds a `comptime_expect_error` snippet with a function
literal now fails.

## Fix

`src/verifier/driver.yo` skips a task whose `func_id` was marked unemittable (`is_fn_unemittable`,
`src/function-value.yo` — the same flag codegen uses to skip the definition), in the task loop and in
`_append_spec_only_reports`. `tests/internal/verifier-twostate.test.yo` ("a definition rejected inside
comptime_expect_error is not a verification task") and the fixture
`tests/spec/fixtures/valid/cee-rejected-definition-is-not-a-task.yo` cover it; `yo verify ./std` reports no
`load-error` again.
