# An argument that takes its type from its parameter is not solved by the other arguments

**Severity:** S2: a legal call is refused, and writing the type at the argument is the way around it. Until v0.2.93 the same
calls passed `yo check` and the emitted C did not compile.

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`).

## Reproducer

```yo
Meters :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
take :: (fn(generic(A : Type), m : Meters(A), scale : A) -> usize)(usize(1));
main :: (fn() -> unit)({
  n := take(.{ v : i32(1) }, i32(1));
  n;
});
export(main);
```

```text
error[E0613]: Cannot infer the type of this argument: `_(v : i32(1))` has the type `Meters(A)`, whose type parameter is not solved where the argument is read.
```

Expected: `A` is `i32`, from `scale`, and the call is accepted, as `take(Meters(i32)(v : i32(1)), i32(1))` is.

## The family

| The parameter | The argument | Verdict |
| --- | --- | --- |
| `m : Meters(A), scale : A` | `.{ v : i32(1) }, i32(1)` | E0613 |
| `comptime(A) : Type, m : Meters(A)` | `i32, .{ v : i32(1) }` | E0613 |
| `f : &Dyn(Fn(x : A) -> i32), s : A`, in either order | `dyn(&k), i32(1)` | E0613 |
| `x : Array(A, usize(2)), s : A` | `[1, 2], i32(1)` | E0605 "Array element type mismatch: Expected type: A", in v0.2.93 too |
| the same, of a method | `SMALL, i32(1)` with `SMALL :: [1, 2]` | E0605 at `i32(1)`: `A` became `comptime_int`, in v0.2.93 too; a function call accepts it |
| `x : Option(Array(A, 2)), s : A`, or a record over `A` | `.Some(SMALL), u8(1)`, `.{ a : SMALL }, u8(1)` | E0601 at the field, in v0.2.93 too |
| `x : Array(A, 2), s : A`, or `s : Option(A)` | `BIG, v` with `BIG :: [3000000000, 1]` and `v : i64` | E1102 "does not fit in i32", in v0.2.97 too; `SMALL, v` is accepted and `A` is `i64` |
| `x : A, s : A` | `FOUR, u8(1)` with `FOUR :: 4` | E0601: `A` became `i32`, in v0.2.93 too |
| `x : Option(A)` alone | `.Some(i32(1))` | E0613; `.Some(i32(1)), i32(1)` at `x : Option(A), s : A` is accepted |

## Root cause

An argument is read with its parameter's DECLARED type as the expected type, before the call's binders have types: the
argument loop of the `FuncVal` arm in `src/evaluator/calls/function.yo` reads the arguments in order and infers the binders
from them afterwards, and the method path (`check_if_function_parameter_matches_argument`, `calls/helper.yo`) solves them one
argument at a time. So the record is built as a `Meters(A)`. `settle_open_argument` retypes one form afterwards, a variant
shorthand, because its payloads are all there is to judge; a record and a `dyn(…)` conversion were lowered at the open type.

A fix reads such an argument last, after the arguments that have a type of their own, as `fn_literal_arg_is_deferred` already
does for a closure literal, with the solved type as the expected one; and takes a binder from a shorthand's payload when
nothing else solves it.
