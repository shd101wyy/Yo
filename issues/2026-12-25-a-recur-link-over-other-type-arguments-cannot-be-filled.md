# A link written `recur` over other type arguments than the constructor's own cannot be filled

**Severity:** S2 — a right program passes `yo check` and fails in the C compiler.

**2026-12-31:** changed. with yo-b1c (961fe83f18) the failure is inside the compiler, not the C compiler: `get_enum_variant_c_name: no C type name found for enum Option(ctfe_result_1)`.

- Filed: 2026-12-25 by the lane of E0958. Status: open. Reproduced with a stage 1 of develop `29e52ed805` and three branches since merged (Linux, clang 21).

## Reproducer

```yo
{ println } :: import("std/fmt");
P :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B, next : Option(Box(recur(B, A)))));
main :: (fn() -> unit)({
  n := P(bool, i32)(a : true, b : i32(1), next : .None);
  m := P(i32, bool)(a : i32(2), b : false, next : .Some(Box.new(n)));
  println(&m.a);
});
export(main);
```

```text
error: call to undeclared function '__yo_fs_14355589121555330814'
```

The call is the `Box.new(n)`. With `next : .None` in both values the program is not affected. Reading the link is refused by `yo check`: its type is an unknown one (`ctfe_result_0`).

The link written by name, `P(B, A)`, crashes the compiler: `issues/fixed/2026-12-19-a-generic-recursive-constructor-over-a-type-parameter-runs-away-minting-structs.md`.

## Root cause

While a function body is validated, `evaluate_recur` (`src/evaluator/exprs/recur.yo`) answers `recur(...)` with an unknown type unless the call is of the type in progress. Taking the constructor's own path instead ends in E0601 here, "Expected: Box(recur_…), Given: Box(P(bool, i32))": the placeholder of `P(bool, i32)` stays in the type of `P(i32, bool)`, which is finished first. For `recur(Option(T))` that path does not end.

## Test

A run of the reproducer in `tests/recursive-enum.test.yo`, beside the other recursive types.
