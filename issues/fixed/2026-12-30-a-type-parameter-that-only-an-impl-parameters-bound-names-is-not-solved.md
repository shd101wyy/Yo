# A type parameter that only the bound of an `Impl(...)` parameter names is not solved

**Severity:** S2

No argument gives `T` a type in `hand :: (fn(generic(T : Type), s : &mut Impl(Sink(T))) -> Impl(FnMut(a : T) -> unit))`, and nothing says so. `yo check`
accepts the call and the C compiler refuses the program. v0.2.97's code does the same.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Sink :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(put : (fn(self : &mut Self, a : A) -> unit)));
K :: (fn(comptime(T) : Type) -> comptime(Type))(struct(xs : ArrayList(T)));
impl(generic(T : Type), K(T), Sink(T)(put : (fn(self : &mut Self, a : T) -> unit)(self.xs.push(a))));
hand :: (fn(generic(T : Type), s : &mut Impl(Sink(T))) -> Impl(FnMut(a : T) -> unit))({ s : &mut s.* }(a : T) => s.put(a));
main :: (fn() -> unit)({
  mut(k) := K(i32)(xs : ArrayList(i32).new());
  {
    mut(h) := hand(&mut k);
    h(i32(3));
  };
  println(&k.xs(usize(0)));
});
export(main);
```

```
error: call to undeclared function 'yo_id_…_ret_unit'; ISO C99 and later do not support implicit function declarations
```

## The borrow checker does not see the body

The literal in `hand` has a parameter whose type is still open, so it counts as one with type parameters of its own, "evaluated at its calls", and
no instance of its body is lowered or judged (`_note_body`, `src/evaluator/yir-build/aggregates.yo`). With `T := Option(&str)` the store of a borrow
that ends is accepted by `yo check`. The C compiler refuses that program as well. Another argument that gives `T` its type (`like : T`) makes the
same literal an E0923.

## Fix

The call is E0613 ("Cannot infer the type parameter"). `unresolved_own_binder` (`src/evaluator/calls/helper.yo`), which finds a type parameter that the result
names and nothing determines, did not look into the signature of an `Impl(Fn(...))` result. It does now, by `collect_somes_with_fn_sigs`.
The result type that the call evaluates names the type variable of the call's own scope, not the declared one; `_open_binder_ids`
(`src/evaluator/calls/function.yo`) adds those of the type parameters that nothing bound.

`T` is not read from the impl by which the hidden type is a `Sink(...)`: no call reads a trait's argument that way, and one for which it matters is E0602.

Tests: `tests/type-soundness.test.yo`, and `type-parameter-of-a-bound-alone-*` in `tests/origins/unsound/`, three programs that `yo check` accepted.

## What to write instead

Write the type argument, `hand(generic(i32), &mut k)`, or give `T` a type by another argument.
