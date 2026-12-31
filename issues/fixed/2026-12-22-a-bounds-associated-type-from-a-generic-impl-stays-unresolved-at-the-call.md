# A call's result `G.Item`, where `G`'s impl is generic, keeps the type `Item` unless the caller annotates it

**Severity:** S2 — a valid program is rejected with an unrelated type error.

**Found:** 2026-12-22, by lane `v0292/deref-store-root`, with the v0.2.91 seed.

## Reproducer

```yo
{ assert } :: import("std/assert");
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
Cur :: trait(Item : Type, cur : (fn(self : &Self) -> Self.Item));
impl(generic(E : Type), where(E <: Copy), Bx(E), Cur(Item : E, cur : (fn(self : &Self) -> E)(self.v)));
_cur :: (fn(generic(G : Type), g : &G, where(G <: Cur)) -> G.Item)(g.cur());
main :: (fn() -> unit)({
  src := Bx(i32)(v : i32(7));
  assert(_cur(&src) == i32(7), "read");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types:
Expected: "bool"
Given: "unit"
  8 |   assert(_cur(&src) == i32(7), "read");
```

- `-> Option(G.Item)` with the payload compared: the same error.
- `(k : i32) = _cur(&src);` passes `yo check`.
- `impl(P, Cur(Item : i32, …))` on a non-generic `P` passes `yo check`, `Option(G.Item)` included.

## The same with an opaque iterator (2026-12-30, v0.2.96)

The argument is an `Impl(Iterator(Item := i64))` that a function returns, and no impl is generic:

```yo
{ println } :: import("std/fmt");
first :: (fn(generic(I : Type), it : I, where(I <: Iterator)) -> Option(I.Item))({
  mut(i) := it;
  i.next()
});
numbers :: (fn(n : i64) -> Impl(Iterator(Item := i64)))(
  gen({ n }() => {
    yield(n);
  })
);
main :: (fn() -> unit)({
  println(`first ${first(numbers(i64(3))).unwrap_or(i64(0))}`);
});
export(main);
```

```text
error[E0610]: No method "unwrap_or" on Option(Item): the type has no field or method with that name.
```

- `match(first(numbers(i64(3))), .Some(v) => println(`first ${v + i64(1)}`), .None => ())` ends in E1301.
- With the `gen(...)` itself as the argument the program compiles and is right.

## Root cause

Two causes. The scan of the generic impls (`_find_methods_from_generic_impls_scan`, `src/evaluator/values/impl.yo`) gave an associated type as the impl
writes it, the impl's own `E`, and wrote the matched types only into functions. An opaque argument's `Item` was read as the trait's
declaration has it, with no regard to the bound that says it.

## Fix

The associated type gets the matched types. `T.Item` at an opaque type is what its bound says, or what the hidden type has
(`src/evaluator/exprs/property-access.yo`).

## Test

`tests/impl-associated-type-bound.test.yo`.
