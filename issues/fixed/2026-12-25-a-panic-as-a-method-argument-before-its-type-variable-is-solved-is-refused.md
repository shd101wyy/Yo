# A `panic(…)` as a method's argument is refused where the parameter's type variable is not solved yet

**Severity:** S2: a legal call is refused, on the method path alone.

- Status: fixed in v0.2.99.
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

Until v0.2.98: E0601 at `panic("no value")`: "Cannot unify incompatible types". Expected: accepted, since a value of type `never` fits every
parameter; the same function called without a receiver accepts it.

## Root cause

The unifier has taken `never` against an open type since v0.2.98, so the call is accepted. The specialization then
took the parameter's type from the argument: `Meters(A)` with `A = i32` was `never` in it. A body that reads the
parameter was refused ("Failed to evaluate, got (m.v)"), in a function as in a method, and one that does not read it
had no lowered form (rule V4: "parameter 1 of the function take has the type never, which is not its definition's
Meters(A)").

## Fix (v0.2.99)

`create_specialized_function_inline` (`src/evaluator/calls/helper.yo`) evaluates the declared type of a parameter
whose argument has the type `never` under the call's type arguments, as it does for every parameter of a function
with a `comptime` parameter. The body's binding of that parameter takes the type found: a method's was made
before the later arguments solved `A`. Test: `tests/never-payload.test.yo`, "a panic is an argument for a parameter built over
a type variable".
