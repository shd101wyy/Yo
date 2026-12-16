# A generic function's `gen` body reads its `Item` type unresolved

**Severity:** S3 — a generic free function whose generator yields a reference (`Item := &T`) is rejected (E0926);
yielding a value works, and so does the same body as a method of a generic `impl`.

## Symptom

Found beside [the `next()` defect](fixed/2026-12-16-next-on-a-generic-functions-impl-iterator-result-has-no-item.md)
while converting `HashMap.keys()` (GENERATORS G-4). Reproducer (`tmp/fixme.yo`):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");

refs :: (fn(generic(T : Type), xs : &ArrayList(T)) -> Impl(Iterator(Item := &T)))(
  gen({ xs }() => {
    for(xs, x => {
      yield(x);
    });
  })
);

main :: (fn() -> unit)({
  mut(a) := ArrayList(i32).new();
  a.push(i32(1));
  mut(it) := refs(&a);
  assert(it.next().is_some(), "one");
});
export(main);
```

The v0.2.89 seed and the tree of `v0290/g4`:

```text
error[E0926]: `x` is a reference (`&i32`): reading the value it refers to is spelled `x.*`
   --> tmp/fixme.yo:7:13
    |
  7 |       yield(x);
    |             ^
note: in `refs` with T = i32, instantiated here
```

## Root cause (traced to the slot, not fixed)

`evaluate_gen` (`src/evaluator/builtins/gen.yo`) takes the item from the slot, the function's result
`Impl(Iterator(Item := &T))`, resolving its type variables in the body's env (`_resolve_some_types_deep`). In a
generic free function's specialization `T` does not resolve there (the trace reads `spelled=T`), so the slot item
is dropped and the first `yield` decides the item. With no expected type, `yield(x)` reads the reference binding
`x` as a value, which is E0926. In a generic `impl`'s method (`HashMap(K, V).keys()`) the binder resolves and the
slot gives `&K`. Under it is the same gap as the `next()` defect: `substitute`'s `TraitT` arm
(`src/types/substitution.yo`) rewrites a trait's member types and keeps its associated-type bindings
(`assoc_constraint_types`) as they are, so a specialized signature's `Iterator(Item := &T)` keeps the declaring
binder. The `next()` fix resolves the bindings of a call's opaque result (`_substitute_assoc_bindings`); the
general fix substitutes them in the `TraitT` arm, which every specialized bound goes through.

Workaround: yield `x.*` (a value item), or write the function as a method of a generic `impl`.
