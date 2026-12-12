# A recursive `Impl(Fn(...))` whose hidden type contains itself passes `check`

**Severity:** S2 — a function whose `Impl(Fn(...))` result is a closure that captures the function's own recursive call passes `yo check` and fails the C compiler on an untranspiled body; such a type is infinite and should be rejected at `check` with the boxing repair.

- Filed: 2026-12-12, found fixing
  [`2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c`](fixed/2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c.md)
  (branch `v0288/sicpfix`). It is SICP exercise 1.43's `repeated` written
  the way the book writes it, through `compose`.

## Reproducer

`issues/repros/2026-12-12-a-recursive-impl-fn-whose-hidden-type-contains-itself-passes-check.yo`:

```yo
{ println } :: import("std/fmt");

compose :: (fn(f : Impl(Fn(x : i64) -> i64), g : Impl(Fn(x : i64) -> i64)) -> Impl(Fn(x : i64) -> i64))(
  { f, g }(x : i64) => f(g(x))
);
inc :: (fn(x : i64) -> i64)((x + i64(1)));
repeated :: (fn(n : i64) -> Impl(Fn(x : i64) -> i64))(
  cond(
    (n == i64(0)) => Impl(Fn(x : i64) -> i64)(x),
    true => compose(inc, repeated(n - i64(1)))
  )
);
main :: (fn() -> unit)({
  f := repeated(i64(3));
  println(`${f(i64(10))}`);
});
export(main);
```

`yo check` prints `evaluator OK`. `yo compile` (the `v0288/sicpfix` stage 1):

```text
r2.c:2463:73: error: call to 'yo_id_5203202490909599106000000' declared with 'error' attribute: yo: the body of yo_id_5203202490909599106000000 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
yo: error: compile: C compiler failed (exit 1) on r2.c
```

`YO_DEBUG_SWALLOW=1 yo check` prints no swallowed error for the file.

## Root cause (traced to the type, not to the site)

The two arms of `repeated` must have one hidden type. The base arm's is the
identity closure; the other arm's is `compose`'s closure, a capture struct
`{ f : fn(i64) -> i64, g : H }` where `H` is `repeated`'s own hidden type. So
`H` would have to equal both the identity closure and a struct containing
`H`: no finite type does. Rust rejects the same program (E0720, "cannot
resolve opaque type"). Here the specialization of `compose` at
`g : <repeated's unresolved Impl>` is made while `repeated`'s body is
evaluated, nothing compares the arms' hidden types or notices the cycle, and
the body's codegen comes out untranspiled.

## Recommendation

Reject at `check`: when a function's `Impl(...)` result is resolved from its
body (`src/evaluator/calls/function-type.yo`, the hidden-type registration),
a body whose value's type mentions the function's own unresolved result
SomeT (or whose arms disagree on the hidden type) is an error naming the
repair, a boxed result: `Rc(Dyn(Fn(x : i64) -> i64))` built with
`dyn(Rc.new(...))`, which is what the SICP book does today.

## Workaround

Return `Rc(Dyn(Fn(x : i64) -> i64))` from `repeated` (and from `compose`), or
write `repeated` with a loop that applies `f` `n` times inside one closure.
