# A same-named `match` binding later in a task keeps an earlier one in a task slot, and aborting the task frees its value twice

**Severity:** S1 — a double free when a task is aborted, in ordinary code with no `unsafe`. The shape is what `yo fix --errors-as-values` writes for every converted call in an `io.async` body (`x := match(e.await(f(e), e), .Ok(v) => v, …)`, then another `.Ok(v) => v`), so every converted task with two such calls and an await between them double-frees on abort: `fetch`'s request task under a deadline, a detached server task at thread exit.

- Filed: 2026-12-04 by lane v84-e3bc (ERRORS_AS_VALUES E-3c), reduced from `tests/http/http.test.yo` "fetch throws Timeout when the server never answers" on the E-3c branch.
- Status: fixed on `v0284/fix-arm-return-drop` (`src/codegen/async/state-machine.yo`, `_lv_walk`).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");
_text :: (fn(io : Io) -> Impl(Future(Result(String, i32), Io)))(
  io.async((e : Io) => .Ok(String.from("a heap string that is long enough to allocate")))
);
_unit :: (fn(io : Io) -> Impl(Future(Result(unit, i32), Io)))(
  io.async((e : Io) => .Ok(()))
);
_task :: (fn(io : Io) -> Impl(Future(Result(usize, i32), Io)))(
  io.async((e : Io) => {
    s := match(e.await(_text(e), e), .Ok(v) => v, .Err(c) => return(.Err(c)));
    e.await(sleep(Duration.from_millis(i64(200)), e), e);
    match(e.await(_unit(e), e), .Ok(v) => v, .Err(c) => return(.Err(c)));
    .Ok(s.len())
  })
);
main :: (fn(io : Io) -> unit)({
  t := io.spawn(_task(io), io);
  io.await(sleep(Duration.from_millis(i64(20)), io), io);
  t.abort();
  println(match(io.await(t.join(io), io), .Some(_) => "completed", .None => "aborted"));
});
export(main);
```

`yo compile tmp/fixme.yo --sanitize address -o fixme && ./fixme` (v0.2.83):

```text
==1773190==ERROR: AddressSanitizer: attempting double-free on 0x785961de2010 in thread T1:
SUMMARY: AddressSanitizer: double-free (/home/yiyiwang/Workspace/Yo-wt/v84-e3c/tmp/aw7+0x127358)
```

The task's abort walk disposes two slots holding the same string:

```c
  if (sm->__yo_walk < 1) {
    if (!(sm->__yo_mv_var_v_11394340859027933763)) {
    yo_id_4683339436075136311000036(&((sm->var_v_11394340859027933763)._cell));
    }
    ...
  if (sm->__yo_walk < 2) {
    if (!(sm->__yo_mv_var_s_9298152652680112539)) {
    yo_id_4683339436075136311000036(&((sm->var_s_9298152652680112539)._cell));
    }
```

Renaming the second binding (`.Ok(u) => u`) or giving its arm the value `()`
makes the first `v` a C local again, and the program prints `aborted`.

## Cause

`compute_cross_boundary_variables` (`src/codegen/async/state-machine.yo`)
gives a local a task slot when its live range contains a suspension. Its walk
(`_lv_walk`) resolves each identifier through the atom's environment; an atom
it cannot resolve (here the second arm's unit-typed `v`, which has no
environment to resolve in) was taken as a read of EVERY local of that name.
That included the first arm's `v`, whose scope had ended at its own arm, so
its range ran past the `sleep` and it got a slot. The arm's value `v` moves
it into `s`, but a move in a bare arm value does not set the slot's move flag
(`_sm_consuming_read`, `src/codegen/exprs/atom.yo`, flags moves recorded as
the variable's `consumed_at_token`), so on abort both the `v` slot and the
`s` slot released the string.

## Fix

The fallback lengthens only the same-named locals whose scope has not ended
at the read: a binding whose scope closed earlier cannot be the one the name
refers to. The first `v` stays a C local, as it is when the names differ.

Regression test: `tests/async/sm-ownership.test.yo`, "an aborted task frees a
local moved out of an earlier same-named match binding once" (an ASan
double-free before the fix).

## Not fixed here

A binding that really is live across an await and is moved out in a bare arm
value cannot occur: a bare arm value holds no await before its move. A block
arm (`.Ok(v) => { e.await(…); v }`) flags the move.
