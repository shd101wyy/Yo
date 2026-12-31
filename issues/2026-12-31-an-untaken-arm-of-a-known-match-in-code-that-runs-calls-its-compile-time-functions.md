# In code that runs, an arm that a known `match` does not take still calls its compile-time functions

**Severity:** S3 — A right program is refused, or takes longer to compile; nothing wrong is compiled.

**Status:** OPEN. Found 2026-12-31. It is what remains of
`issues/fixed/2026-12-31-a-match-on-a-known-value-runs-the-compile-time-writes-of-the-arms-it-does-not-take.md`.

**Program:**

```yo
{ println } :: import("std/fmt");
half :: (fn(comptime(n) : i32) -> comptime(i32))({
  comptime_assert((n % i32(2)) == i32(0), "an even number");
  n / i32(2)
});
f :: (fn(comptime(k) : i32) -> i32)(
  match(
    k,
    i32(3) => i32(1),
    _ => half(k)
  )
);
main :: (fn() -> unit)({
  println(`${f(i32(3))}`);
});
export(main);
```

**Output:** the assertion of `half` fails for `f(i32(3))`, whose arm does not call `half`:

```text
error: an even number
note: in `f`, instantiated here
```

With `if(k == i32(3), i32(1), half(k))` in place of the `match` the program prints 1. In a function that returns a
compile-time value the `match` is right too.

A `match` that initialises a variable of the module is the same case: the C holds each arm of it.

A call in such an arm also costs its time, and can reach a limit of the compile-time evaluation.

**Cause:** the C of a function that runs holds every arm of the `match`, so an arm that is not taken is evaluated, and
the calls in it are made, because the C is written with their values. An `if` on a known value evaluates and emits the
branch it takes alone.

**Repair:** the same for a `match` on a known value: evaluate and emit only the arm that is taken.
