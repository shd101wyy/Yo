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
