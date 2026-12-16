# How to write a generator

`gen(() => body)` makes an iterator from straight-line code. The body runs until a `yield(v)`, which
hands `v` to the consumer and pauses there; the consumer's next step continues after it. When the body
ends, the iterator is finished. `for(g, x => body)` and the adapters (`.map(f)`, `.take(n)`, ...)
consume a generator like any iterator. A function that returns one has the result type
`Impl(Iterator(Item := T))`.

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

- The capture list names what the body uses from outside: `gen({ xs, n }() => ...)`. A reference
  parameter is captured by name; an owned parameter (a `String`, an `ArrayList`, another iterator)
  moves into the generator. Captures are read-only: to step a captured iterator, move it into a
  local first, `mut(it) := src;`, then call `it.next()`.
- Locals of the body keep their values across a `yield`.
- `yield(v)` is written directly in the `gen` body: inside its `while`, `for`, `cond` and `match` is
  fine; inside another closure, or in a function the body calls, is an error.
- A borrow of the body's OWN locals or of an owned capture may not be live across a `yield` (a paused
  generator is a value that can be moved). A captured reference is fine across a `yield`.
- `return()` ends the generator early; a body that never ends is fine (the consumer stops it).
- Use this style for all nine functions.
