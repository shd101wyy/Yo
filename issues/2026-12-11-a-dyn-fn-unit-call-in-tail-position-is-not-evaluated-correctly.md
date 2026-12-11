# A `Dyn(Fn(...) -> unit)` call as a tail expression is rejected with "Last expression in begin is not evaluated correctly"

**Severity:** S2 — a valid program is rejected by the parser/evaluator with an
internal message ("Last expression in \"begin\" is not evaluated correctly")
instead of a diagnostic, so the code cannot be written in the natural shape.
A `Dyn(Fn(...) -> unit)` call is a statement; as the whole body of a block it is
the block's tail expression, and that is the form that fails. Wrapping it in
`{ …; }` is the workaround.

- Filed: 2026-12-12, found writing SICP-in-Yo chapter 3 (`sicp-yo`), while
  writing the memoized `force` for §3.4's `delay`/`force`.
- No duplicate: `issues/` holds no doc about `Dyn(Fn(...) -> unit)` at a tail
  position; the nearest is
  [`2026-11-10-a-bare-call-of-an-impl-fn-callable-as-a-projection-body-is-e0601`](../2026-11-10-a-bare-call-of-an-impl-fn-callable-as-a-projection-body-is-e0601.md)
  (a different receiver kind, a different error).

## Reproducer

`issues/repros/2026-12-11-a-dyn-fn-unit-call-in-tail-position-is-not-evaluated-correctly.yo`:

```yo
{ println } :: import("std/fmt");

T :: struct(run : Rc(Dyn(Fn() -> unit)));

// The call is the whole body, so it is the block's tail.
call_run :: (fn(t : &T) -> unit)(t.run.*.());

main :: (fn() -> unit)({
  println(`ok`);
});
export(main);
```

`yo check`:

```text
error: Last expression in "begin" is not evaluated correctly:
(((t.run).(*)).(()))
  --> f4.yo:4:35
  |
4 | call_run :: (fn(t : &T) -> unit)(t.run.*.());
  |                                  ^
```

Expected: the program compiles; `call_run`'s body calls the stored procedure.

## What works

The same call in a **block** with a trailing `;` is accepted and runs:

```yo
call_run :: (fn(t : &T) -> unit)({
  t.run.*.();
});
```

A `Dyn(Fn(...) -> i64)` call in tail position returning a value also works
(it is an expression with a type); only the `unit` return at tail position
fails.

## Root cause (not yet traced)

The tail-expression check in `src/evaluator/exprs/begin.yo` (or wherever the
"Last expression in \"begin\" is not evaluated correctly" message lives — it is
an internal check, not an E-code) does not recognize a `Dyn` trait-object call
as an expression whose value is `unit`. `(t.run).(*).(())` is the desugared
form the message prints; the check sees a call whose value is not the block's
declared `unit` and reports the internal inconsistency rather than accepting it.

## Workaround

Write the call in a block:

```yo
call_run :: (fn(t : &T) -> unit)({
  t.run.*.();
});
```

Chapter 3 of the book uses this spelling throughout.

## Fix

Open. The reproducer is the regression test; it should compile and print `ok`
once fixed.
