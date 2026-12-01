# A resumable value in Yo: a state struct

A value the caller drives step by step implements the prelude trait `Coroutine(R)`. Each step passes
one `R` in and gets a `CoroutineState(Y, T)` back: `.Yielded(value)` (more to come) or
`.Complete(result)` (finished; never resume it again). Write a struct holding everything the next
step needs (usually a phase enum), and implement `resume` by hand. `R` is a type: `u8`, `String`, or
a reference such as `&Config`. A reference argument is borrowed for that one call only, so never
store it in `self`.

```yo ignore
MeanPhase :: enum(Running, Done);
derive(MeanPhase, Copy, Clone);
Mean :: struct(phase : MeanPhase, sum : i64, n : i64);
impl(
  Mean,
  Coroutine(i64)(
    Yield : i64,
    Return : i64,
    resume : (fn(self : &mut Self, arg : i64) -> CoroutineState(i64, i64))(
      match(
        self.phase,
        .Running => cond(
          (arg < i64(0)) => {
            self.phase = .Done;
            .Complete(self.n)
          },
          true => {
            self.sum = (self.sum + arg);
            self.n = (self.n + i64(1));
            .Yielded(self.sum / self.n)
          }
        ),
        .Done => panic("resumed after completion")
      )
    )
  )
);
running_mean :: (fn() -> Mean)(Mean(phase : .Running, sum : i64(0), n : i64(0)));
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

- Write `resume` for every phase. Each arm sets the phase the next call starts from.
- The consumer needs `mut(c)`, because `resume` takes `&mut self`.
