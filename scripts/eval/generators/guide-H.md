# How to write an iterator by hand

An iterator is a struct that implements the `Iterator` trait: `next` returns `.Some(item)` or `.None`
when finished. `for(it, x => body)` consumes any iterator. A struct that holds a reference to its
source takes an origin parameter.

```yo
// The squares of the even elements of a borrowed list.
EvenSquares :: (fn(comptime(p) : Origin) -> comptime(Type))(
  struct(xs : &(ArrayList(i32), p), i : usize)
);
impl(
  generic(p : Origin),
  EvenSquares(p),
  Iterator(
    Item : i32,
    next : (fn(self : &mut Self) -> Option(i32))({
      while(self.i < self.xs.len(), {
        v := self.xs(self.i);
        self.i = (self.i + usize(1));
        cond(
          ((v % i32(2)) == i32(0)) => {
            return(.Some(v * v));
          },
          true => ()
        );
      });
      .None
    })
  )
);
even_squares :: (fn(generic(p : Origin), xs : &(ArrayList(i32), p)) -> EvenSquares(p))(
  EvenSquares(p)(xs : xs, i : usize(0))
);
```

- All state that must survive between two `next` calls is a field of the struct.
- An owned field (for example an `ArrayList(i32)` used as a stack) is fine beside a reference field.
- Use this style for all four functions.
