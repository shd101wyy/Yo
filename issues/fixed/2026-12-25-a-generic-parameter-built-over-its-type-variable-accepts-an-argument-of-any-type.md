# A generic parameter built over its type variable accepts an argument of any type

**Status:** fixed (v0.2.94, #2770): the same report as `issues/fixed/2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type.md`. Test: `tests/argument-at-a-solved-parameter-type.test.yo`.

**Severity:** S1 — `yo check` accepts a type error and the program runs: a `Feet(i32)` passed at `m : &Meters(A)` compiles and
prints `3 metres`. The declared type of such a parameter is not enforced at all.

- Filed: 2026-12-25, found by the YIR validator (rule V4) on a review program of the loans lane that passes a
  `&Array(&i32, 1)` at a `&[A]` parameter.
- No open issue names it.

## Reproducer

```yo
{ println } :: import("std/fmt");
Meters :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
Feet :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
length :: (fn(generic(A : Type), m : &Meters(A), scale : A) -> A)(m.v);
main :: (fn() -> unit)({
  f := Feet(i32)(v : i32(3));
  println(`${length(&f, i32(1))} metres`);
});
export(main);
```

`yo` v0.2.93 compiles it, and it prints `3 metres`. Expected: E0601 at `&f`, as for a parameter that names no type variable
(`length :: (fn(m : &Meters(i32)) -> i32)(m.v)`):

```text
error[E0601]: Cannot unify incompatible types:
Expected: "Meters(i32)"
Given: "Feet(i32)"
```

## The family (v0.2.93)

Each callee is `fn(generic(A : Type), b : <the parameter>, …) -> usize`; every row should be E0601 at the call.

| The parameter | The argument | Verdict |
| --- | --- | --- |
| `&Meters(A)`, with `scale : A` at an `i32` | `&Feet(i32)` | accepted, runs |
| `&Meters(A)` | `&i32` | accepted by `check` |
| `Option(A)` and `&Option(A)` | `i32` and `&i32` | accepted by `check` |
| `&Array(A, usize(2))` | `&i32` | accepted by `check` |
| `&[A]`, a body that does not read `b` | `&i32` | accepted, runs |
| `&[A]`, a body that calls `b.len()` | `&Array(i32, 3)` | accepted by `check`, then invalid C |
| `&Option(A)`, a body that matches on `b` | `&i32` | E0609, inside the callee |
| `&[A]`, a body that calls `b.len()` | `&i32` | E0610, inside the callee |

The invalid C of the array row (`count(&xs)`, where the program has to write `count(unsize(&xs))`):

```text
error: indirection requires pointer operand ('Array_int32_t_3' invalid)
```

## Root cause (not traced)

What the emitted C shows: the instance is made for the argument's own type. For the array row its name holds
`rtparam0_Array_i32__3_`, not a slice, so its body is evaluated with `b` of that type and an error is raised only where the body
needs the declared one. `A` stays unbound when no other argument settles it; when one does (`scale : A`), the parameter is
still not compared with the argument.

Two places to look at: the unifier (`src/evaluator/types/synthesizer.yo`), which seems to return without an error for two
constructors that differ, and the argument check in `src/evaluator/calls/function.yo` (`_ac_p_generic`), which skips a
parameter whose type is generic.

## Test

With the fix, `comptime_expect_error` for each row of the table, naming E0601, beside the accepted `length(&Meters(i32)(…), i32(1))`
and `count(unsize(&xs))`.
