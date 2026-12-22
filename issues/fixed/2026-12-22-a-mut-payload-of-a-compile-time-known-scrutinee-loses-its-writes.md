# A `mut` payload of a scrutinee known at compile time loses its writes

**Severity:** S1 — wrong output in plain safe code, with no error and no warning. A second face is unsound: a borrow of such a payload is not tracked, so it can be returned (a use after return).

Found 2026-12-22 by lane `v92-ref-place-origins`. Reproduces with v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  match(
    Option(i32).Some(i32(7)),
    .Some(mut(v)) => {
      v = (v + i32(1));
      println(v.to_string());
    },
    .None => ()
  );
});
export(main);
```

v0.2.91 prints `7`. Expected: `8`.

Measured on v0.2.91, output against the expected value:

- Wrong: a write to the payload, once, in a loop, or in a guarded arm; the same with a `::` constant as the scrutinee, with a bare `mut(v)` pattern, and with a tuple pattern `(mut(p), k)`; a write to a struct payload's field in a loop; `f(&mut v)` with a struct payload and `f(&mut v.n)`, whose write is lost; a payload with a `Drop`, whose drop sees the old value.
- Refused although correct: `p := &mut v` and `r := &v` ("compile-time value with no runtime storage to alias"), and `&mut v` in a closure's capture list ("A borrow capture cannot name `v`: it is a compile-time value with no runtime storage").
- Does not compile in C: a write to a nested field, `p.b.n = …`.
- Accepted although wrong: returning a borrow of the payload (`.Some(v) => .Some(&v)`), storing one in a holder that outlives the `match` (`o = .Some(&v)`), writing the payload while a `&` borrow of it is live, and moving it while it is lent.

Workaround on v0.2.91: rebind the payload, `.Some(v0) => { mut(v) := v0; … }`.

## Root cause

`evaluate_match` (`src/evaluator/exprs/match.yo`) added a payload whose value is known as a compile-time-only variable, whatever code the `match` is in. A compile-time variable's reads are folded where the evaluator reaches them, so a write in a loop, a branch or a callee never reaches a later read, and every borrow, move and drop rule skips such a variable. `v := i32(7)` in the same place is a run-time binding.

## Fix

A known scrutinee selects the arm and nothing else. In code that runs, a payload is a run-time binding (`_payload_stays_compile_time`); an immutable one keeps its known value, so it can still be an array length or a type argument, and a `mut` one has none. A payload stays a compile-time binding where the `match` is compile-time code itself (a module-level value, a function that returns a compile-time value, a compile-time execution) and where its type has no run-time form.

One form was still accepted by this fix alone: a borrow of a payload whose type is `Copy` (`Option(i32)`), stored in a holder that outlives the `match`. It is not about a known scrutinee: a run-time `Option(i32)` did the same, because the names of a pattern had no scope end. `issues/fixed/2026-12-22-a-mutable-pattern-binding-has-no-live-range-so-a-join-into-it-holds-nothing.md` gave them one, and with both fixes it is E0911 for a run-time and for a known scrutinee (`tests/origins/unsound/pattern-binding-copy-payload-{lent,known-lent}.yo`, each with a control).

## Tests

`tests/match-known-scrutinee.test.yo`; `tests/origins/unsound/known-scrutinee-payload-*.yo`.
