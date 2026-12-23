# `Self` in a parameter's default is the caller's type

**Status:** fixed (v0.2.93).
**Severity:** S1: a silent wrong answer. A default such as `(n : usize) ?= size_of(Self)`, used by a call inside another type's `impl`, is computed with that other type.

Found 2026-12-23 by lane v92-self-in-operand. The published v0.2.91 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
B :: struct(b : u64);
impl(
  B,
  d : (fn(self : &Self, (n : usize) ?= size_of(Self)) -> usize)({
    self;
    n
  })
);
A :: struct(a : u8);
impl(
  A,
  m : (fn(self : &Self) -> usize)({
    self;
    b := B(b : u64(1));
    b.d()
  })
);
main :: (fn() -> unit)({
  a := A(a : u8(1));
  println(`${a.m()}`);
});
export(main);
```

It prints 1; 8 is right.

Each called inside `impl(A, …)`; 8 is right.

| Default | Before |
| --- | --- |
| of a method's parameter; of a static member's | 1 |
| of a `comptime` parameter, a value (`size_of(Self)`) or a type (`?= Self`) | 1 |
| of a `comptime` function's parameter, left out or passed as `undefined` | 1 |
| of a member of a generic `impl`, called on a value or as `G(u64).d()` | 1 |
| of a trait's member as the `impl` writes it, also by `(B <: P).d(&b)` and in a blanket `impl` | 1 |

A static call from a plain function was `error[E0401]: Variable "Self" not found.` at the default.

Other expressions of the callee, right before and after: an `ensures`, a `requires` that names a run-time parameter, a
`where` clause, a parameter type and a result type. A `requires` over compile-time values was wrong in the same way:
[2026-12-23-a-requires-decided-at-the-call-reads-the-callers-self.md](2026-12-23-a-requires-decided-at-the-call-reads-the-callers-self.md).
A struct field's default is another bug:
[2026-12-23-self-in-a-struct-fields-default-is-an-empty-type.md](../2026-12-23-self-in-a-struct-fields-default-is-an-empty-type.md).

No default in `src/` or `std/` names `Self`.

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`, the `pi >= n_args` branch) evaluates an omitted
parameter's default over the definition's scope (`default_param_eval_env`), but with the caller's `ctx.self_type`, and
`evaluate_identifier` reads `Self` there before it looks at the environment. A static call from a plain function has
none, hence the E0401.

The other two places that evaluate a default, the inline call path and an argument written `undefined`
(`src/evaluator/calls/function.yo`), did the same.

## Fix

The function's record of its defaults keeps what `Self` is where the function is written
(`FuncParamDefaultExprs.def_self`), and all three places evaluate the default under it (`default_argument_self`). When
that type still names a generic `impl`'s binders, the call's receiver takes its place.

Test: `tests/self-in-a-parameter-default.test.yo`.

The mirror image of
`2026-12-23-self-in-an-operators-right-operand-is-the-left-operands-type.md`: there the caller's expression was read
under the callee's `Self`. A related open one:
[2026-10-30-self-in-a-static-methods-signature-resolves-to-the-callers-impl-receiver-under-inference.md](../2026-10-30-self-in-a-static-methods-signature-resolves-to-the-callers-impl-receiver-under-inference.md).
