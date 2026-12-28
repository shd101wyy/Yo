# A function with `comptime(T) : Type` and the result `Impl(Future(T))` is E0604 at its definition

**Severity:** S2: a right program is refused. With `generic(T : Type)` it is accepted.

Found 2026-12-28, as shape 4 of
[`a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract`](fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md).
It needs neither a closure nor a call.

## Reproducer

```yo
t1 :: (fn(comptime(T) : Type, f : Impl(Future(T)), io : Io) -> Impl(Future(T)))(io.async({ f }(io : Io) => io.await(f)));
main :: (fn(_io : Io) -> unit)(());
export(main);
```

```text
error[E0604]: Function body has type `Impl(Future(T))`, but the declared result type is `Impl(Future(T))`.
```

The same with `f : Impl(Fn() -> T)` and the body `io.async({ f }(_io : Io) => f())`. A result `Impl(Fn() -> T)` is right:
`(fn(comptime(T) : Type, f : Impl(Fn() -> T)) -> Impl(Fn() -> T))({ f }() => f())` checks.

## Cause (suspected, not traced)

The two types print the same, so the `T` in the declared result and the `T` in the future's output are two type variables of
one name. A `generic` binder has one occurrence that both share.
