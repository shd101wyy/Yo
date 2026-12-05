# A `for` over a `String` lost its hint to walk `s.chars()`

**Severity:** S3 — a diagnostic regression. `for(&s, c => …)` on a `String` gave a bare `No method "into_iter" on String` with no hint at the walk that works. `tests/for-read-walk.test.yo` asserts the hint, so it was red on every develop leg that reached it: both wasm legs, the hollow sweep, ubuntu and ubuntu-arm shard 2/4, macos-latest 0/2 and macos-26-intel 0/3. On each `--bail` shard it also hid every file after it.

- Filed: 2026-12-05 by lane v84-devred (develop runs 47414849286 … 47518403436).
- Status: fixed on `fix/v84-devred-3` (`src/evaluator/calls/function.yo`, `_no_method_help`).

## Reproducer

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("ab");
  for(&s, c => {
    _ := c;
  });
});
export(main);
```

`yo check` (develop 6ec9e7aec):

```text
error[E0610]: No method "into_iter" on String: the type has no field or method with that name. `s` is a String; its payload str has no field or method "into_iter" either.
Receiver slot types probed: &String, &&String, &mut &String, String, &mut String.
  --> /tmp/v84devred/walk.yo:4:3
  |
4 |   for(&s, c => {
  |   ^
help: run `yo explain E0610` for more information
```

The test (wasm32_wasi, run 47499614295):

```text
error: comptime_expect_error: the expression raised an error, but not the expected one.
- Expected text: for(s.chars(), c => …)
- Raised: No method "into_iter" on String: the type has no field or method with that name. ...
```

## Root cause

STD_RUST_ALIGNMENT S-5 (#2259, 252566798) deleted `String`'s by-value `into_iter`, so a `String` now has no `IntoIterator` at all. The hint lives in `_reject_explicit_ref_receiver_slot_of`, which fires only when a borrowed `for` resolves `into_iter` to a by-value method. With no method left to resolve, that hint is unreachable, and the miss reaches the generic E0610 message. S-5's Tier 1 did not include `tests/for-read-walk.test.yo`.

## Fix

`_no_method_help` adds a help line when the missing method is the `into_iter()` that a `for` lowers to (`for_desugar_site_of` on the callee): `for(xs, …)`, `for(&xs, …)` and `for(&mut xs, …)` walk what `into_iter()` returns, `T` implements no `IntoIterator`, and a `String` is walked with `for(s.chars(), c => …)` or `for(s.bytes(), b => …)`. The help is on the miss itself, so the value form `for(s, …)` gets it too.

## Regression test

`tests/for-read-walk.test.yo` "read_walk_over_a_string" (its `comptime_expect_error` for `for(s.chars(), c => …)`) fails on develop 6ec9e7aec and passes with the fix: 9 of 9.
