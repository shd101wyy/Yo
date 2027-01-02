# A type with an origin parameter behind a `&Dyn(Tr)` does not compile

**Severity:** S2: a right program is accepted by `yo check` and its C does not compile. No wrong code runs.

**Status:** FIXED in v0.2.100, with `tests/dyn.test.yo` (found 2026-12-28 with v0.2.95's compiler).

## Reproduction

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Nm :: trait(nm : (fn(self : &Self) -> usize));
Nd :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(a : &(String, p)));
impl(generic(p : Origin), Nd(p), Nm(nm : (self -> self.a.len())));
main :: (fn() -> unit)({
  x := String.from("x");
  n := Nd(x)(a : &x);
  (d : &Dyn(Nm)) = dyn(&n);
  println(d.nm());
});
export(main);
```

```text
error: use of undeclared identifier '__yo_wrap___yo_t_7783288158535879022___yo_t_12837193794983469338_P___yo_v_nm'
```

`n.nm()` in place of `d.nm()` works (without the line that makes `d`), and so does a `&Dyn(Nm)` of a type with a type parameter (`impl(generic(T : Type), Nd(T), ...)`).

## Cause

The table's methods come from `_generic_impl_method_for_dyn` (`src/evaluator/values/dyn.yo`), which makes a call and takes the instance that the call makes. Origins make no instance: an `impl` that is generic in origins alone is called by its own function, so there was nothing to take, and the table named a wrapper that nothing emits.

## Fix

Where the call makes no instance, the method is the `impl`'s own function.

## Beside it

`dyn(&k.*)` in the default member of a trait, `k` its `Impl(Tr)` parameter, did not compile for the same reason at another place: the copy of the default in an `impl` runs only through the instances that its calls make, and a table for its open `Impl(Tr)` was registered all the same. `_find_function_calls_in_node` (`src/codegen/functions/collection.yo`) registers none for a place whose type is open. `tests/origins/unsound/impl-parameter-erased-with-a-cell-by-a-default-member-pos.yo`.
