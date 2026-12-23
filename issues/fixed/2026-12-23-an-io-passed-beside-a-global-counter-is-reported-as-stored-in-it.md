# An `Io` passed beside a `&mut` to a module-level number is reported as stored in it, and the real rule (E0916) is not named

**Severity:** S3: a wrong diagnostic. The program is rejected either way, but the message speaks of a use after free that cannot happen and hides the rule that applies.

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

With the fix it is E0916: `g_turns` is a mutable module-level binding with no run-time borrow flag, so it cannot be lent to a call.

## Cause

`require_raw_ptr_arguments_outlive_written_places` (`src/evaluator/exprs/assignment.yo`) took every `&mut` argument for a place the callee can store the `Io` in, and never asked whether the place can hold one. An `i32` cannot.

## Fix

A place whose type is a number, a `bool` or a `unit` is no destination (`_raw_store_is_primitive_place`). Any other type is still one, a struct of numbers included: the rule goes with Generation B, so it is not made more exact than this.

Test: `tests/raw-pointer-handle-flow.test.yo`, "an Io passed beside a `&mut` to a module-level number is no store of the Io", with the row beside it that a `&mut Option(Io)` is still refused by the flow rule.
