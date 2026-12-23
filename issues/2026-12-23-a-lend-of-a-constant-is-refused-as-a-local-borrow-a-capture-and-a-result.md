# A `&` lend of a constant is refused as a local borrow, in a capture list and as a function's result

**Severity:** S2. Correct programs are rejected. The workaround is to lend the constant to a call (`f(&C)`) or in a payload (`.Some(&C)`).

A constant lent with `&` is a static object since `issues/fixed/2026-12-22-a-lend-of-a-compile-time-constant-is-the-address-of-a-stack-temporary.md` (VERDICTS-74 rule 3), so these lends could be accepted too. Before it there was no storage to refer to, and they were refused for that reason.

Filed 2026-12-23. It takes over the last row (`r := &G`) of `issues/fixed/2026-11-11-a-lend-of-a-module-level-constant-in-a-constructor-field-emits-the-address-of-a-literal.md`.

## Reproducers

`issues/repros/2026-12-23-a-lend-of-a-constant-is-refused-as-a-local-borrow-a-capture-and-a-result.yo`:

```yo
{ println } :: import("std/fmt");
C :: i32(7);
main :: (fn() -> unit)({
  r := &C;
  println(r.*.to_string());
});
export(main);
```

```text
error: Cannot borrow "C" (`&C`): it is a compile-time value with no runtime storage to alias.
```

`(l : &(i32, static)) = &C` and a closure's capture list `{ &C }` give the same error.

As a function's result, `issues/repros/2026-12-23-a-lend-of-a-constant-is-refused-as-a-local-borrow-a-capture-and-a-result-result.yo`:

```yo
{ println } :: import("std/fmt");
C :: i32(7);
seven :: (fn() -> &(i32, static))(&C);
main :: (fn() -> unit)({
  r := seven();
  println(r.*.to_string());
});
export(main);
```

```text
error: `&C` lends a borrow: it is written as a call argument to a `&T` parameter, as a `match` scrutinee, as a tuple element, or as a local borrow (`y := &C`), and is not an expression of its own.
```

That message is about any `&x` in tail position. The body `C` without the marker is E0604 (`Function body has type i32, but the declared result type is &i32`), so a constant has no spelling here at all.

## Fix

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) and the capture list take the constant's static object, as a call argument does (`_lent_constant_address`, `src/codegen/exprs/other-fn-call.yo`). Which spelling a result takes is to be decided with it. Tests: rows in `tests/origins/unsound/` that expect `accept`, and `tests/constant-lend.test.yo`.
