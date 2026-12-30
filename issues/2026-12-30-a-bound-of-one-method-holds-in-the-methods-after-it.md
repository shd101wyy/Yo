# A bound that one method puts on the impl's type variable holds in the methods after it

**Severity:** S3

A method may bound the type variable of its impl: `a : (fn(self : &Self, where(T <: Clone)) -> T)(...)`. The bound is then also
taken for granted in the methods that follow it in the same `impl`. Whether a generic body is accepted depends on the order of the
methods.

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  W(T),
  a : (fn(self : &Self, where(T <: Clone)) -> T)(self.v.clone()),
  bad : (fn(self : &Self) -> T)(self.v.clone())
);
main :: (fn() -> unit)({
  w := W(i32)(v : i32(3));
  println(w.a().to_string());
});
export(main);
```

`yo check` accepts it. With `bad` before `a` it says, as it should in both orders:

```
error[E0634]: no bound of `T` provides `clone` (`T` declares no bound)
```

A call of `bad` at a type that is not `Clone` is still an error, so no wrong program is built. What is missing is the error at the
definition.

Cause: the bounds of a type variable are one mutable cell that every holder of the variable shares (`SomeTBounds`,
`src/types/definitions.yo`). `_add_where_clause_constraint` (`src/evaluator/types/function.yo`) puts the method's bound into the
cell of the impl's `T`, and nothing takes it out again.

A second effect: the text of a function's type spells the bounds, and the six digits that tell functions of one position apart in the
C are a hash of that text (`_function_identity`, `src/codegen/utils/index.yo`). So how far the generic bodies of a module are
evaluated shows in the names of the C. The names of `HashSet.contains` changed with
`perf(evaluator): an instance that a trial asks for at an open type waits with its body` for this reason alone.

The way out is the one of `issues/questions/2026-11-02-should-a-somet-carry-its-bounds-immutably-from-construction.md`, or a bound of
a method kept in the method's own environment.
