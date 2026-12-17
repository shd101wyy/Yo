# How to write an iterator by hand

An iterator is a struct that implements the `Iterator` trait: `next` returns `.Some(item)`, or `.None`
when it is finished. `for(it, x => body)` consumes any iterator, and the adapters (`.map(f)`,
`.take(n)`, ...) apply to it. A function that returns one has the struct's type as its result type.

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

- All state that must survive between two `next` calls is a field of the struct. `next` reads and
  writes it through `self`; each call resumes from what the fields say.
- A struct that holds a reference to its source takes an origin parameter, as above. A struct that
  owns its source (a `String`, an `ArrayList`, another iterator) holds it as a plain field, and the
  function moves it in.
- A struct over a type parameter is written the same way:
  `Pair :: (fn(comptime(I) : Type) -> comptime(Type))(struct(inner : I, last : Option(i32)))`, with
  `impl(generic(I : Type), where(I <: Iterator(Item := i32)), Pair(I), Iterator(...))`. Step the
  inner iterator with `self.inner.next()`.
- An iterator that never returns `.None` is fine: the consumer decides when to stop (`.take(n)`).
- Use this style for all nine functions.
