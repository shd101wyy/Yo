# The loan pass refuses sound generic bodies whose type variables are open

**Severity:** S3 — no program is refused today: the pass judges the instances of a generic body and drops what it would say of the body itself. It stands in the way of reporting a borrow error of a generic function at its definition.
**Found:** 2026-12-30, while the verdict on each open body was compared with those on its instances ([`INSTANCES_BY_SUBSTITUTION`](../plans/backlog/INSTANCES_BY_SUBSTITUTION.md) §4.1).

A generic function that nobody calls gets no borrow error. To report one at the definition, the pass has to judge the
body with its type variables open, and there it must accept what is right for every type. For 27 bodies of `std` and one
of `src/evaluator/async/await-analysis.yo` it does not.

```yo
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(
  generic(T : Type),
  where(T <: Hash),
  W(T),
  Hash(
    hash : (fn(generic(H : Type), self : &Self, hasher : &mut H, where(H <: Hasher)) -> unit)(self.v.hash(hasher))
  )
);
Src :: trait(pull : (fn(self : &mut Self, io : Io) -> Impl(Future(unit))));
S :: (fn(comptime(A) : Type) -> comptime(Type))(struct(inner : A));
impl(
  generic(A : Type),
  where(A <: Src),
  S(A),
  Src(
    pull : (fn(self : &mut Self, io : Io) -> Impl(Future(unit)))(
      io.async({ self : &mut self.* }(io : Io) => io.await(self.inner.pull(io)))
    )
  )
);
P :: (fn(comptime(I) : Type, comptime(A) : Type) -> comptime(Type))(struct(inner : I, held : Option(A)));
impl(
  generic(I : Type, A : Type),
  where(I <: Iterator(Item := A)),
  P(I, A),
  fill : (fn(self : &mut Self) -> unit)({
    self.held = self.inner.next();
  })
);
```

`yo check` accepts it, and should. With a scratch change that asks the pass about open bodies too, its answers for the three
members are `E0923@8:99:N1`, `E0923@19:9:classes` and `E0923@30:15:N1` (code, place, rule).

## The bodies

| Shape | Bodies of `std` | Rule |
| --- | --- | --- |
| `v.hash(hasher)` with `v : T` and `hasher : &mut H` | 9: `prelude.yo` 9819, 9876, 9938, 10009, 10239, 10328, 11352; `array-list.yo` 1851; `btree-map.yo` 686 | N1 |
| an `io.async` block that borrows a parameter and is the `Impl(Future(…))` that a member returns | 9: `async/stream.yo` 158, 187, 228, 268, 301; `async/mutex.yo` 308, 337, 369; `io/index.yo` 203 | `classes` |
| an item of an inner iterator put into the iterator that holds it | 3: `prelude.yo` 12971, 12988, 13098 | N1 |
| a closure that captures a callable by `&mut` and is handed on | 5: `array-list.yo` 2014, 2056; `btree-map.yo` 623; `hash-set.yo` 521; `sync/once.yo` 195 | N1 |
| a key looked up by another type | 1: `hash-set.yo` 145 | N1 |

Lines are those of 2beaca03e6.

## Cause

Not looked into beyond the rule that refuses. For the first shape: the call's signature has two type variables, `Self`
and `H`, and the pass takes it that what the one holds may be stored in the other. At an instance neither holds a
reference, and there is nothing to store.
