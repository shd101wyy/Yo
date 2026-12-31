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

Not traced. The impl's `Item` is its own binder `E`; the reading that fits the four results is that the call's result
type is resolved to that `E` (or left as `Item`) and is not substituted with `i32` from the receiver `Bx(i32)`.
`issues/fixed/2026-11-26-a-generic-comptime-associated-type-return-is-left-unresolved.md` is the compile-time twin for a
concrete impl.
