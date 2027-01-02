# A wrapper over a generator is refused as a `&mut Dyn(Iterator(…))`

**Severity:** S3 (a right program is refused)

**Found:** 2027-01-02 by the borrow reader, on af7f3143c6 (the sum of v0.2.100). Both modes refuse it (the two checkers together, and
`YO_BORROW_FACTS=pass`). v0.2.99 refuses it too, with E0908 and another reason: "Cannot pass `__yo_dyn_receiver_next` as the
`self : &mut Self` receiver".

## Reproducer

```yo
{ println } :: import("std/fmt");
Take :: (fn(comptime(I) : Type) -> comptime(Type))(struct(it : I, left : i32));
impl(
  generic(I : Type),
  where(I <: Iterator(Item :: i32)),
  Take(I),
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(Self.Item))(
      if(self.left <= i32(0), .None, {
        self.left = (self.left - i32(1));
        self.it.next()
      })
    )
  )
);
sum :: (fn(it : &mut Dyn(Iterator(Item :: i32))) -> i32)({
  mut(n) := i32(0);
  while(
    true,
    match(
      it.next(),
      .Some(x) => {
        n = (n + x);
      },
      .None => {
        break;
      }
    )
  );
  n
});
take :: (fn(generic(I : Type), it : I, left : i32, where(I <: Iterator(Item :: i32))) -> Take(I))(Take(I)(it : it, left : left));
main :: (fn() -> unit)({
  mut(t) := take(
    gen(() => {
      mut(i) := i32(1);
      while(true, {
        yield(i);
        i = (i + i32(1));
      });
    }),
    i32(4)
  );
  println(sum(dyn(&mut t)));
});
export(main);
```

```text
error[E0923]: A member of the bound here may be given a reference of any origin (a `Dyn` does not say of which), and the impl of this type may keep it as its own type argument, which has one origin: a reference that ends would be read through the value later.
   --> it.yo:25:15
   |
25 |   println(sum(dyn(&mut t)));
   |               ^^^
```

Expected: `10`. No member of `Iterator(Item :: i32)` is given a reference beside its receiver, and the item is an `i32`, so there is nothing the
impl could keep.

Accepted with both checkers: the bare generator behind the same `Dyn`, the same wrapper over an iterator that is a written `impl`, the
wrapper over the generator without a `Dyn`, and a wrapper over a closure. So it takes the three together: a generator, a generic type around
it, and a `Dyn`.

## Cause

Not looked for. The message is that of the pass for a member of an impl that may keep what it is given (`src/evaluator/loans/explain.yo`,
with the stores that `src/evaluator/loans/ties.yo` reads from the impl). Here the type argument is a generator's frame.

## What to write instead

A function over the type of the value, `sum :: (fn(generic(I : Type), it : &mut I, where(I <: Iterator(Item :: i32))) -> i32)(…)`.
