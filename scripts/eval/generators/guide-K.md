# How to write a generator

`gen(() => body)` makes an iterator from straight-line code. The body runs until a `yield(v)`, which
hands `v` to the consumer and pauses there; the consumer's next step continues after it. When the body
ends, the iterator is finished. `for(g, x => body)` consumes a generator like any iterator. A function
that returns one has the result type `Impl(Iterator(Item := T))`.

```yo ignore
// The squares of the even elements of a borrowed list.
even_squares :: (fn(xs : &ArrayList(i32)) -> Impl(Iterator(Item := i32)))(
  gen({ xs }() => {
    mut(i) := usize(0);
    while(i < xs.len(), {
      v := xs(i);
      i = (i + usize(1));
      cond(
        ((v % i32(2)) == i32(0)) => {
          yield(v * v);
        },
        true => ()
      );
    });
  })
);
```

- The capture list names what the body uses from outside: `gen({ xs, n }() => …)`. A reference
  parameter is captured by name.
- Locals of the body keep their values across a `yield`.
- `yield(v)` is written directly in the `gen` body: inside its `while`, `for`, `cond` and `match` is
  fine; inside another closure, or in a function the body calls, is an error.
- To pass on another generator's items: `for(other(args), v => yield(v));`
- A borrow of one of the body's OWN locals may not be live across a `yield` (a paused generator is a
  value that can be moved). A captured reference is fine across a `yield`.
- A generator cannot contain itself. A recursive use is boxed:
  `for(Box.new(walk(t, child)), v => yield(v));`. Recursion costs a box per call and the items pass
  through every level, so a deep traversal is better written with an explicit stack in one generator.
- `return()` ends the generator early. The body's value is unit.
- Use this style for all four functions.
