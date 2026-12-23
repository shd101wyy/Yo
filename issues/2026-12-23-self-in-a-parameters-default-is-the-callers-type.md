# `Self` in a parameter's default is the caller's type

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

| Call | Result |
| --- | --- |
| `b.d()` in a plain function | 8, right |
| `b.d()` in `impl(A, …)` | 1 |
| `B.s()` for a static member `s : (fn((n : usize) ?= size_of(Self)) -> usize)(n)`, in `impl(A, …)` | 1 |
| `B.s()` in a plain function | `error[E0401]: Variable "Self" not found.` at the default |

No default in `src/` or `std/` names `Self`.

## Root cause

`try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`, the `pi >= n_args` branch) evaluates an omitted
parameter's default over the definition's scope (`default_param_eval_env`), but with the caller's `ctx.self_type`, and
`evaluate_identifier` reads `Self` there before it looks at the environment. A static call from a plain function has
none, hence the E0401.

The mirror image of
`2026-12-23-self-in-an-operators-right-operand-is-the-left-operands-type.md`: there the caller's expression was read
under the callee's `Self`. A related open one:
[2026-10-30-self-in-a-static-methods-signature-resolves-to-the-callers-impl-receiver-under-inference.md](2026-10-30-self-in-a-static-methods-signature-resolves-to-the-callers-impl-receiver-under-inference.md).
