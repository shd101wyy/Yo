# A binder under the future result of a closure parameter stays abstract: `f : Impl(Fn() -> Impl(Future(Option(T), Io)))` awaits to `Option(T)`, not `Option(i32)`

**Severity:** S2 — a valid generic async combinator (a retry, a bounded fan-out, anything that takes a closure and awaits the future it returns) is rejected with E0610 or E0604, or its caller receives a value of the abstract type `T`. The workaround is to give the future its own binder and bound it in `where`.

- Filed: 2026-12-03 by the Effect-TS audit lane ([`plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md`](../plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md), FX2), while writing `retry(delays, op, io)`.
- Status: open.
- Reproduces on the v0.2.81 seed with its bundled std, and on a develop-built binary (`49b26f1f4`) with the tree's std at `55ae1f102`.
- Not a duplicate of `issues/fixed/a-generic-t-bound-by-a-closure-returning-a-future-is-not-inferred.md`: there `T` is the whole future (`f : Impl(Fn() -> T)`), and that works. Here `T` is under the future. Not `issues/2026-11-28-a-comptime-type-that-no-runtime-parameter-names-is-abstract-in-the-body.md` either: the third shape below has `T` named by a runtime parameter and solved.

## Reproducers

Each is a file under `issues/repros/`, prefix `2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract`.

**1. The caller receives `T`** (`….yo`; expected output `1`):

```yo
{ println } :: import("std/fmt");

twice :: (fn(generic(T : Type), f : Impl(Fn() -> Impl(Future(T, Io))), io : Io) -> Impl(Future(T, Io)))(
  io.async({ f }(io : Io) => {
    _a := io.await(f(), io);
    io.await(f(), io)
  })
);

one :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => i32(1))
);

main :: (fn(io : Io) -> unit)({
  v := io.await(twice({ io }() => one(io), io), io);
  println(`${v}`);
});
export(main);
```

```text
error[E0610]: No method "to_string" on T: the type has no field or method with that name.
Receiver slot types probed: T, &T, &mut T, &&T.
   --> issues/repros/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.yo:18:11
   |
18 |   println(`${v}`);
   |           ^
```

`twice` itself is accepted; the error is at the caller's use of `v`, whose type is the callee's binder.

**2. The body sees `Option(T)`** (`…-body.yo`; expected output `true`): `has :: (fn(generic(T : Type), f : Impl(Fn() -> Impl(Future(Option(T), Io))), io : Io) -> Impl(Future(bool, Io)))` with the body `r := io.await(f(), io); r.is_some()`.

```text
error[E0610]: No method "is_some" on Option(T): the type has no field or method with that name.
Receiver slot types probed: Option(T), &Option(T), &mut Option(T), &&Option(T).
   --> issues/repros/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract-body.yo:7:6

note: in `has`, instantiated here
```

The note lists no binding for `T`.

**3. `T` is solved, and the awaited value is still `Option(T)`** (`…-solved-elsewhere.yo`; expected output `1`): the same function with a `fallback : T` parameter, called as `or_else(i32(7), { io }() => one(io), io)`.

```text
error[E0610]: No method "unwrap_or" on Option(T): the type has no field or method with that name.

note: in `or_else` with T = i32, instantiated here
```

So this is not only inference. The instance has `T = i32`, and the occurrence of `T` under `Future` in the closure parameter's result was not rewritten.

**4. `T` passed explicitly** (`…-explicit.yo`): `twice :: (fn(comptime(T) : Type, f : Impl(Fn() -> Impl(Future(T, Io))), io : Io) -> Impl(Future(T, Io)))`, called as `twice(i32, …)`.

```text
error[E0604]: Function body has type `Impl(Future(T, Io))`, but the declared result type is `Impl(Future(T, Io))`.
```

The two types print the same. One `T` is the parameter and the other is the unsubstituted occurrence.

**5. The spelling that works** (`…-where.yo`; prints `1`): the future is a binder of its own.

```yo
{ println } :: import("std/fmt");

twice :: (
  fn(generic(T : Type, F : Type), f : Impl(Fn() -> F), io : Io, where(F <: Future(T, Io))) -> Impl(Future(T, Io))
)(
  io.async({ f }(io : Io) => {
    _a := io.await(f(), io);
    io.await(f(), io)
  })
);

one :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => i32(1))
);

main :: (fn(io : Io) -> unit)({
  v := io.await(twice({ io }() => one(io), io), io);
  println(`${v}`);
});
export(main);
```

A closure that returns a plain value has no such problem: `has :: (fn(generic(T : Type), f : Impl(Fn() -> Option(T))) -> bool)(f().is_some())` checks and runs.

## Root cause (suspected, not traced)

Shape 3 says the instance knows `T` and one occurrence of it is missed. Two comments in the evaluator describe the neighbourhood:

- `_gc_collect_binder_sites` (`src/evaluator/calls/function.yo`): "a binder's occurrence inside a parameter's `Fn` bound does not always carry the same `frame_level` as the entry in the declaration's own `forall_types`", measured on `wrap(generic(R), f : Impl(Fn() -> R), io) -> Impl(Future(R, Io))`.
- Step 6b of the call path (`src/evaluator/calls/helper.yo`): "the async pipeline keeps the future output as an UNRESOLVED SomeType through eval".

The occurrence here is under both: inside the `Fn` bound's result, as the output of a `Future`. The trace starts where a specialized callee's parameter types are rewritten (`evaluate_function_parameter_type_again`), with shape 3 as the test: after it, `f`'s type should read `Impl(Fn() -> Impl(Future(Option(i32), Io)))`.

E-6 (`ERRORS_AS_VALUES`) removes the row argument from these types and does not change the shape.

## A first attempt (2026-12-28), not merged

Branch `v0296/closure-future-binder`. It found two causes for shapes 1 to 3:

- **At the call.** `src/evaluator/values/anonymous-function.yo` records the type of a closure's body
  (`register_closure_body_type`) only when no type variable is in it. A future is an `Impl(...)`, a variable in form, so
  nothing was recorded and `T` stayed unsolved. With a future of a closed output recorded, `T = i32` is solved.
- **In the instance.** The closure parameter's rebuild (`_capbind_` in `src/evaluator/calls/helper.yo`) copies the declared
  bound with its `T`. `_resolve_wrapper_carriers_from_env` does not resolve that occurrence: the environment holds
  `T := i32`, and the occurrence, inside a second wrapper, has a frame level that is not connected to it.

The first half alone is worse than none: at ada9422c47 this program goes from E0610 to invalid C, because the call is typed
and the instance is not.

```yo
{ println } :: import("std/fmt");
twice :: (fn(generic(T : Type), f : Impl(Fn() -> Impl(Future(T))), io : Io) -> Impl(Future(T)))(
  io.async({ f }(io : Io) => {
    _a := io.await(f());
    io.await(f())
  })
);
one :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => i32(1))
);
main :: (fn(io : Io) -> unit)({
  v := io.await(twice({ io }() => one(io), io));
  println(`${v}`);
});
export(main);
```

```text
error: expected expression
  sm->var__a_11854302538263373569 = ;
```

The branch's tip (eb4a006af6) reads the binder by its name in the instance. It is not built or tested.

Shape 4 is another bug, which needs no closure:
[`a-comptime-type-parameter-under-a-future-result-is-e0604`](2026-12-28-a-comptime-type-parameter-under-a-future-result-is-e0604.md).

## Test

Once fixed, shapes 1 to 3 as cases in `tests/async-generic-future-return.test.yo`, each failing before the fix. Shape 5 passes today and can land first as a guard.
