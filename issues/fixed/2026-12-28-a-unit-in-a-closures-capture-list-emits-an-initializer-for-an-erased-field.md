# A `unit` in a closure's capture list emits an initializer for an erased field

**Severity:** S2 — a valid program passes `check` and does not compile.

**Status:** fixed (v0.2.96).

## Reproducer

```yo
{ Thread } :: import("std/thread");

main :: (fn(io : Io) -> unit)({
  u := ();
  t := Thread(unit).spawn({ u }(tio : Io) => ());
  t.join();
});
export(main);
```

```
error: expected expression
  ... = (__yo_t_...){ .__yo_v_u =  };
```

Any closure with a capture list did it, not only a spawned one: a closure passed to an `Impl(Fn() -> R)` parameter, a cloned closure, a generic one at `T = unit`, a closure in an `io.async` body, and `io.async` over a block that never awaits.

## Cause

A `unit` field is erased from the capture struct. `generate_closure_construction` (`src/codegen/exprs/closures.yo`) still wrote its initializer. The two builders for `io.async` blocks skip it since `issues/fixed/a-unit-parameter-captured-by-an-io-async-body-emits-an-initializer-for-an-erased-field.md`.

## Fix

The closure's builder skips it too. An entry that computes a `unit` still runs, once and in its place.

`unit` is the only type whose field is erased: every other type without content keeps one byte in C, so its initializer has a field to go to. An empty struct, one with a `Drop`, `Array(i32, 0)` and `Array(unit, 3)` were tried as captures (alone, among others, read in the body, borrowed, captured implicitly, by an `io.async` block, inside one, by a spawned closure), and a struct whose only field is a `unit` in four of these forms. All of them compiled and ran without the fix.

Test: `tests/unit-as-value-type.test.yo` (three tests), `tests/thread.test.yo` "a spawned closure captures a unit local".
