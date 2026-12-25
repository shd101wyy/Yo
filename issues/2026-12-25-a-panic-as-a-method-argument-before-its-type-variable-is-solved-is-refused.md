# A `panic(…)` as a method's argument is refused where the parameter's type variable is not solved yet

**Severity:** S2: a legal call is refused, on the method path alone.

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`). The compiler before that change gives the same error.

## Reproducer

```yo
{ panic } :: import("std/assert");
Meters :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
Host :: struct(k : i32);
impl(Host, take : (fn(generic(A : Type), self : &Self, m : Meters(A), scale : A) -> usize)(usize(1)));
main :: (fn() -> unit)({
  n := Host(k : i32(1)).take(panic("no value"), i32(1));
  n;
});
export(main);
```

E0601 at `panic("no value")`: "Cannot unify incompatible types". Expected: accepted, since a value of type `never` fits every
parameter; the same function called without a receiver accepts it.

## Root cause

Not traced to the line. A method takes its arguments one by one (`check_if_function_parameter_matches_argument`,
`src/evaluator/calls/helper.yo`) and unifies `Meters(A)`, open at that point, with `never`; the unifier has no rule for `never`
against an open type.
