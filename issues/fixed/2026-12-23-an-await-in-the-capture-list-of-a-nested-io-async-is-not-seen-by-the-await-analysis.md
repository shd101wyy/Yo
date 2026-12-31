# An `await` in the capture list of a nested `io.async` is not seen by the frame's analysis

**Severity:** S1 — heap-use-after-free in safe code, with no diagnostic; in the simpler shape the emitted C does not
compile.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/async.yo` at `177afb9393`;
run with AddressSanitizer on `coord-logs/v93/s1/k2-b` (`ir-decisions-probes/p15b.yo`, `p15.yo`).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
mk :: (fn(n : i32) -> String)(`a string that is long enough to be on the heap ${n}`);
val :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => {
    e.await(yield_now(e));
    n
  })
);
task :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => {
    _z := e.await(val(n, e));
    e.await(io.async({ a : mk(n), b : e.await(val(n, e)) }(g : Io) => println(`async ${a} ${b}`)));
    n
  })
);
main :: (fn(io : Io) -> unit)({
  h1 := io.spawn(task(i32(1), io));
  h2 := io.spawn(task(i32(2), io));
  _a := h1.await();
  _b := h2.await();
});
export(main);
```

With `--sanitize address`: `heap-use-after-free`, a read of 48 bytes. clang also warns that the C local that holds
`mk(n)` is used uninitialized after `case 3: goto __yo_resume_3;`.

Without the line `_z := …` the C does not compile: `no member named '__fz…_capture' in 'struct …_state_t_frame_struct'`.
The line hides it because its await of the same wrapper gives the frame those fields.

## Cause

The capture list of an `io.async` is evaluated by the enclosing task, but the walkers treat the whole call as another
task's body and skip it:

- `src/evaluator/async/await-analysis.yo:488` (`should_skip_body`): the await gets no await point, so the frame has no
  fields for it;
- `_collect_operand_holds_walk` (`src/codegen/exprs/async.yo:396`): an earlier entry gets no slot, so its C local is read
  after the resume, when it holds nothing of this task;
- `expr_contains_await` and its twin (`src/expr-traversal.yo:346`, :434).

A plain closure with the same capture list, in the same place, prints the right values (run, `p13.yo`).

## Fix

`nested_body_capture_list(e)` (`src/expr.yo`) answers the capture list of a call whose closure is another task's body, or of
a closure literal. Each walk that skips such a body now goes through that list first: `expr_contains_await`,
`expr_contains_yield` and `expr_contains_while_with_await` (`src/expr-traversal.yo`), the suspension analysis
(`src/evaluator/shared/suspension-analysis.yo`), `collect_branch_await_exprs` (`src/codegen/async/state-code-gen.yo`) and the
operand holds (`_collect_capture_list_holds`, `src/codegen/exprs/async.yo`), which lay out a frame slot for an entry that a
later entry's await separates from its use. Test: `tests/async/await-in-capture-list.test.yo`.
