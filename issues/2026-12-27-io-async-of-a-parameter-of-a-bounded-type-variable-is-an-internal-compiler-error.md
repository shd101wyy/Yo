# `io.async(f)` of a parameter whose type is a bounded type variable is an internal compiler error

**Severity:** S2: a valid program does not compile. v0.2.94 refuses it with the same error; the closure and function
values that `io.async` takes since v0.2.95 do not include this one.

## Reproducer

```yo
{ println } :: import("std/fmt");
run :: (fn(generic(F : Type), f : F, io : Io, where(F <: (Fn(e : Io) -> usize))) -> Impl(Future(usize)))(io.async(f));
main :: (fn(io : Io) -> unit)({
  n := run((_e : Io) => usize(4), io);
  println(io.await(n));
});
export(main);
```

`yo check` accepts it. `yo compile` ends with:

```
error[E1301]: internal compiler error: io.async must return a Future type
```

Awaited inside `run` (`io.await(io.async(f))`) it is `await argument must be a Future type`. With `f : Impl(Fn(e : Io) -> usize)`,
or with the literal `io.async({ f }(e : Io) => f(e))`, the program prints 4.

## Cause

Not traced. The error is raised in `generate_io_async_sync_call` (`src/codegen/exprs/async.yo`), whose call has no future type.
