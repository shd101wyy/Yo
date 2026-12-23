# An `Io` passed beside a `&mut` to a module-level number is refused as if the callee could store it there

**Severity:** S3: a correct program is rejected. A function that takes a counter and an `Io` cannot be called with a module-level `mut` counter.

- **Status:** fixed in the PR that lands VERDICTS-112 Generation A (v0.2.93).
- **Found:** 2026-12-23, by `tests/async-await.test.yo` once `pragma(Pragma.AllowUnsafe)` stopped turning the flow rule off in it: the rows that expect "is a mutable module-level binding" got this error first.
- **Affects:** v0.2.92 and before, in a file without the pragma.

## Reproducer

```yo
{ yield_now } :: import("std/async/waker");
mut(g_turns) := i32(0);
_turn :: (fn(n : &mut i32, io : Io) -> unit)({
  io.await(yield_now(io));
  n.* = (n.* + i32(1));
});
main :: (fn(io : Io) -> unit)({
  _turn(&mut g_turns, io);
});
export(main);
```

`yo check` of v0.2.92:

```text
error: Passing 'io' (type 'Io') to a call that can store it through 'g_turns': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives 'g_turns'. The argument is not flowable:
  io
```

## Cause

`require_raw_ptr_arguments_outlive_written_places` (`src/evaluator/exprs/assignment.yo`) took every `&mut` argument for a place the callee can store the `Io` in, and never asked whether the place can hold one. An `i32` cannot.

## Fix

A place whose type is a number, a `bool` or a `unit` is no destination (`_raw_store_is_primitive_place`). Any other type is still one, a struct of numbers included: the rule goes with Generation B, so it is not made more exact than this.

Test: `tests/raw-pointer-handle-flow.test.yo`, "an Io is passed beside a `&mut` to a module-level number", with the row beside it that a `&mut Option(Io)` is still refused.
