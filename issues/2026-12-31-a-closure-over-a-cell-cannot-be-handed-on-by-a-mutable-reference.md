# A closure over a cell cannot be handed on by a `&mut`

**Severity:** S3

A function that takes `f : &mut Impl(FnMut() -> i32)` and returns a closure over it is right for each closure `f`, and for one that captures `&c`, where `c` is a `Cell` or a
`RefCell` that may hold a borrow, the instance is refused. v0.2.97 refuses it too. `f : &Impl(Fn() -> i32)` and `f : Impl(FnMut() -> i32)` are accepted.

```yo
{ println } :: import("std/fmt");
{ Cell } :: import("std/sync/cell");
bymut :: (fn(f : &mut Impl(FnMut() -> i32)) -> Impl(FnMut() -> i32))({ f : &mut f.* }() => f());
main :: (fn() -> unit)({
  c := Cell(Option(&str)).new(.None);
  (mut(k) : Impl(FnMut() -> i32)) = ({ &c }() => match(c.get(), .Some(_) => i32(1), .None => i32(0)));
  {
    mut(a) := bymut(&mut k);
    println(a());
  };
  println(k());
});
export(main);
```

```
error[E0923]: This makes the origin inside `f`'s pointee and the result's origin one origin, and nothing says they are: an origin behind a `&mut`, or in a cell, is
invariant, since a reference of one could be stored there and read as the other.
note: in `bymut`, instantiated here
```

## Cause

The literal's slot is opaque and has one origin, which stands for all that the captures hold. What `f` leads to may hide a cell (`_has_no_cell`, `src/evaluator/loans/relate.yo`,
says no for this instance), so `_fill_slot` (`loans/derive.yo`) makes the two one, and the signature has them as two origins: the one of `f`'s pointee and the one of the result.

## What to write instead

Lend it as `&Impl(Fn() -> i32)`, or give the closure itself.
