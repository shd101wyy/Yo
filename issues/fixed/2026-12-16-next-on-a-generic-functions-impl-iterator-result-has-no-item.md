# `next()` on a generic function's `Impl(Iterator)` result has no `Item`

**Severity:** S2 — `m.keys().next()` on a `HashMap` stopped compiling when G-4 made `keys()` a generator; a valid
call is E0610/E0601, or passes `yo check` and emits invalid C.

## Symptom

Found converting `HashMap.keys()`/`values()` to generators (GENERATORS G-4). A function or method generic over `T`
whose result is `Impl(Iterator(Item := X))` with `X` naming `T` (`HashMap(K, V).keys()` is
`-> Impl(Iterator(Item := &K))`): `for` and the adapters (`cloned()`, `count()`, `fold`) take the result, and a
direct `next()` does not. Reproducer (`tmp/fixme.yo`):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");

W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(xs : ArrayList(T)));
impl(
  generic(T : Type),
  W(T),
  vals : (fn(self : &Self) -> Impl(Iterator(Item := T)))(
    gen({ self }() => {
      for(&self.xs, x => {
        yield(x.*);
      });
    })
  )
);

main :: (fn() -> unit)({
  mut(a) := ArrayList(i32).new();
  a.push(i32(1));
  w := W(i32)(xs : a);
  mut(it) := w.vals();
  assert(it.next().is_some(), "one");
});
export(main);
```

The v0.2.89 seed and the tree of `8dbf0fdca` (stage 1):

```text
error[E0610]: No method "is_some" on Option(Item): the type has no field or method with that name.
```

With `Item := &T` (and `yield(x)`) the program passes `yo check` and the C fails: `initializing '__yo_t_…' with an
expression of incompatible type '__yo_t_…'` at each `it.next()`. The same with a generic free function
(`fn(generic(T : Type), xs : &ArrayList(T)) -> Impl(Iterator(Item := T))`). The non-generic forms work.

## Root cause

A receiver typed by an opaque result answers `next` from its bound (`get_receiver_methods_of_bounds_from_env`'s
`SomeT` walk), and the call's result type reads `Item` from the bound's associated-type binding
(`_bound_assoc_type`). For a generic callee that binding is the declared `Item := T`: the call resolves its result
with `evaluate_function_return_type_again` → `_resolve_some_types_deep`, which, for a wrapper `SomeT` (`Impl(...)`)
the env leaves unbound, resolves the type variables its trait carriers name (`collect_wrapper_trait_somes`) and
substitutes them back (`_substitute_wrapper_carriers`). Both walked `Future` and `Fn` carriers only, and
`substitute`'s `TraitT` arm keeps a trait's `assoc_constraint_types` as they are, so the `T` in
`Iterator(Item := T)` stayed the callee's binder. The item read back abstract: `Option(Item)` for a generator (whose
own impl the bound path never consults), and an `Option(T)` that only looked right for a struct-returning body
(`xs.into_iter()`), whose C then failed to transpile (E1301).

## Fix

`collect_wrapper_trait_somes` collects the type variables in a trait's associated-type bindings, and
`_substitute_wrapper_carriers` substitutes them (`_substitute_assoc_bindings`, `src/evaluator/types/function.yo`):
the call's result is `Impl(Iterator(Item := i32))`, same identity, its resolution kept. The generic-impl method
path (`calls/helper.yo`) resolves them from the callee env. A generic free function's binders do not resolve by
level in a fresh call env, so the call resolves them by name, as it does the declared result's own type variables
(`src/evaluator/calls/function.yo`, beside the name-keyed `s_ret`).

Test: `tests/generators.test.yo`, "next() on a generic function's or method's generator result" (E0610 before);
`tests/collections/hash-map.test.yo`'s `m.keys().next()` and the generator test there. The same change fixes
[a generic free function's generator that yields references](2026-12-16-a-generic-functions-gen-body-reads-its-item-type-unresolved.md).
A struct-returning body (`-> Impl(Iterator(Item := T))` returning `xs.into_iter()`) still fails to transpile at
`it.next()` (E1301): that is the open
[`Impl(Iterator)` transpile defect](../2026-12-10-an-impl-iterator-parameter-given-a-functions-impl-iterator-result-fails-to-transpile.md),
noted there.
