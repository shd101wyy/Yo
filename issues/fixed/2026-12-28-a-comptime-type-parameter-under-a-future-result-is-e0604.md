# A function with `comptime(T) : Type` and the result `Impl(Future(T))` is E0604 at its definition

**Severity:** S2: a right program is refused. With `generic(T : Type)` it is accepted.

Found 2026-12-28, as shape 4 of
[`a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract`](2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md).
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

## What to write instead

`(fn(generic(T : Type), f : Impl(Future(T)), io : Io) -> Impl(Future(T)))`, called without the type. The E0604 says so.

## Cause (traced in part, 2026-12-31)

A body with a `comptime` parameter is evaluated at the definition, a `generic` one only per instance. Inside a future's
output the two spellings of `T` do not compare as one variable, so the definition is refused.

Skipping that check is not enough: a call of such a function does not get `T` in its result. A trial that skipped it found

- the runtime call path (`_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`) has no `comptime` parameter
  among the binders it substitutes into an `Impl(Future(T))` wrapper, and the re-evaluated result type `Impl(Future(i32))`
  is computed but not adopted;
- resolving the wrapper's carriers by name from the callee env there, and substituting the parameter in
  `create_specialized_function_inline`, still left `Impl(Future(T))` at `io.await`.

So the type of the call is taken from somewhere else that was not found.

The same gap shows without E0604, in programs `yo check` accepts, and with `Impl(Fn(...))` results:
[`a-comptime-type-parameter-under-an-impl-result-miscompiles`](2026-12-31-a-comptime-type-parameter-under-an-impl-result-miscompiles.md).

## Fixed (2026-12-31, v0.2.99)

At the definition the output of `io.async` over a parameter `f : Impl(...)` is not known (the closure waits for `f`'s one type), so
there is nothing to compare with `T`: the check is left to the instances when the output of the body's future is open
(`futures_of_open_output`, `src/evaluator/trait-checking.yo`). A body whose output is known and is not `T` is E0604 still. A call has
its type by the repair of `2026-12-31-a-comptime-type-parameter-under-an-impl-result-miscompiles.md`.

Test: `tests/comptime-type-impl-result.test.yo`.
