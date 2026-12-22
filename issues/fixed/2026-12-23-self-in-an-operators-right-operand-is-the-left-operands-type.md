# `Self` in an operator's right operand is the left operand's type

**Severity:** S1: silent wrong values in ordinary methods. `usize(0) + size_of(Self)` in an `impl` of a one-byte type is 8.

Found 2026-12-23 by lane v92-default-instance-key, with a probe of trait defaults. The published v0.2.91 has it; the
code is as old as the self-hosted compiler (2026-08-07).

## Reproducer

```yo
{ println } :: import("std/fmt");
A :: struct(a : u8);
impl(
  A,
  right : (fn(self : &Self) -> usize)(usize(0) + size_of(Self)),
  left : (fn(self : &Self) -> usize)(size_of(Self) + usize(0))
);
main :: (fn() -> unit)({
  a := A(a : u8(7));
  println(`${a.right()} ${a.left()}`);
});
export(main);
```

It prints `8 1`; `1 1` is right. Every binary operator did it, a `..` range's end among them, and so did what the
operand contains: a nested operator, and the argument of a call (`usize(0) + f(size_of(Self))`).

An associated constant on the right was refused, or was another type's:

```text
error[E0406]: No member "LIMIT" on the type i32: it has no field, constant or method with that name.
  |   r : (fn(self : &Self, x : i32) -> bool)(x < Self.LIMIT),
```

Right before and after: arguments of methods, static members, trait-qualified calls, functions and constructors, an
index, and a unary operator.

## Root cause

An operator's dispatch (`src/evaluator/calls/function.yo`) sets `ctx.self_type` to the receiver, the left operand's
type, around the whole call: a trait's default operator body (`!=`) reads `Self` when the call specializes it. The
call evaluates its argument expressions inside the same window.

## Fix

The dispatch hands the caller's `Self` to the call (`EvalContext.pending_caller_self`, read and cleared at the entry of
`try_to_call_function_with_arguments`), and each argument expression is evaluated under it (`_evaluate_argument`,
`src/evaluator/calls/helper.yo`). The callee's body keeps the receiver.

Test: `tests/self-in-an-operand.test.yo`.
