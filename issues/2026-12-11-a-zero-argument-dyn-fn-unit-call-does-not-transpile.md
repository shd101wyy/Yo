# A zero-argument `Dyn(Fn() -> unit)` call does not transpile

**Severity:** S2 — calling a zero-argument `Dyn(Fn() -> unit)` fails codegen.
`yo check` accepts the program; the emitted C contains a call to a function
whose body "failed to transpile", so the C compiler rejects the binary. A
`Dyn(Fn(x : T) -> unit)` call with an argument works, so the defect is the
zero-argument calling convention of a boxed `unit` closure — the shape every
callback, thunk and memoized promise uses.

- Filed: 2026-12-12, found writing SICP-in-Yo chapter 3 (`sicp-yo`) while
  writing §3.4's memoized `delay`/`force`.
- No duplicate: `issues/` holds no doc about a zero-argument `Dyn` call. The
  nearest is
  [`2026-11-10-a-bare-call-of-an-impl-fn-callable-as-a-projection-body-is-e0601`](../2026-11-10-a-bare-call-of-an-impl-fn-callable-as-a-projection-body-is-e0601.md)
  (a different receiver kind, a different error) and
  [`2026-11-10-a-fn-value-lent-to-a-projections-impl-fn-slot-emits-a-void-pointer-argument`](../2026-11-10-a-fn-value-lent-to-a-projections-impl-fn-slot-emits-a-void-pointer-argument.md)
  (a call argument, not the callee).

## Reproducer

`issues/repros/2026-12-11-a-zero-argument-dyn-fn-unit-call-does-not-transpile.yo`:

```yo
{ println } :: import("std/fmt");

say :: (fn() -> unit)(println(`hi`));

run_it :: (fn(f : &Rc(Dyn(Fn() -> unit))) -> unit)({
  f.*.();
});

main :: (fn() -> unit)({
  (impl_fn : Impl(Fn() -> unit)) = (() => say());
  (f : Rc(Dyn(Fn() -> unit))) = dyn(Rc.new(impl_fn));
  run_it(&f);
});
export(main);
```

`yo check` accepts it. `yo compile … --optimize 0`:

```text
/tmp/t28.c:2390:3: error: call to 'yo_id_15629164540792850686000000' declared with 'error' attribute: yo: the body of yo_id_15629164540792850686000000 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
 2390 |   yo_id_15629164540792850686000000(__yo_v_f);
1 error generated.
```

## What works

- `Dyn(Fn(x : i64) -> unit)` called as `f.*(7)`: compiles and runs (verified
  with the same `run_it` shape, one `i64` parameter).
- A zero-argument closure stored in an `Impl(Fn() -> unit)` and called
  directly: `(|impl_fn|)()` — compiles and runs.
- A `Dyn(Fn(...) -> i64)` zero-argument call: not tried for `i64`, but the
  `unit` zero-argument case is what fails, so this is the `unit` path.

## Root cause (not yet traced)

The emitter's `Dyn` call path (`src/codegen/exprs/call.yo` or the trait-object
call builder) has no codegen for a zero-argument boxed call: with one argument
it can pass the argument through the vtable slot, and with none it reaches a
path that emits a call to a malformed function. `could not transpile` is the
definition-time evaluation failing inside the generated helper — the same
family as the `void *` capture bug filed separately
(`issues/2026-12-11-a-closure-capturing-a-lent-impl-fn-parameter-emits-void-star-star.md`).

## Workaround

Give the `Dyn` one `unit` argument, and call it as `f.*.(())`:

```yo
(f : Rc(Dyn(Fn(x : unit) -> unit))) = dyn(Rc.new(Impl(Fn(x : unit) -> unit)(x => body)));
f.*.(());
```

That is the spelling chapter 3 uses for `Thunk.run`.

## Fix

Open. The reproducer is the regression test; it should compile and print `hi`
once fixed.
