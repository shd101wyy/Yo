# A resumable value in Yo: `coro`

A value the caller drives step by step is a coroutine. `coro((first : R) => body)` makes one, and
the function returns it as `Impl(Coroutine(R)(Yield := Y, Return := T))`. Each step passes one `R`
in and gets a `CoroutineState(Y, T)` back: `.Yielded(value)` (more to come) or `.Complete(result)`
(finished; never resume it again).

- The parameter binds the FIRST resume's argument.
- `yield(v)` hands `v` to the caller, suspends, and evaluates to the NEXT resume's argument.
- The body's value is the result; `return(v)` ends early.
- Captured variables are listed like a closure's: `coro({ user }(x : String) => …)`.
- `R` may be a reference such as `&Config`. Each resume lends a new one, so do not keep it past the
  next `yield`: reassign it with the yield's value.

```yo ignore
running_mean :: (fn() -> Impl(Coroutine(i64)(Yield := i64, Return := i64)))(
  coro((first : i64) => {
    mut(sum) := i64(0);
    mut(n) := i64(0);
    mut(x) := first;
    while(x >= i64(0), {
      sum = (sum + x);
      n = (n + i64(1));
      x = yield(sum / n);
    });
    n
  })
);
```

The consumer is a loop with a `match`:

```yo ignore
mut(c) := running_mean();
match(
  c.resume(x),
  .Yielded(mean) => println(`mean ${mean}`),
  .Complete(n) => println(`done after ${n}`)
);
```

- `yield` is written directly in the `coro` body: inside its `while`, `for`, `cond` and `match` is
  fine; inside another closure, or in a function the body calls, is an error.
- A reference into a local of the body must not be alive across a `yield`.
- The consumer needs `mut(c)`, because `resume` takes `&mut self`.
