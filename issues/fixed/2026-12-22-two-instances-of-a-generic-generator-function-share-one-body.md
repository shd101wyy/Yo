# Two instances of a generic function that ends in `gen` or `coro` share one body

**Severity:** S1 — safe code computes with another instance's type or `comptime` value, and a `yields`, `accepts` or `completes` clause declared on a generic function is never checked at run time; both compile without a word.

## Reproducer

```yo
{ println } :: import("std/fmt");
f :: (fn(comptime(U) : Type, d : i32) -> Impl(Iterator(Item := i32)))(
  gen({ d }() => {
    yield(d + i32(size_of(U)));
  })
);
main :: (fn() -> unit)({
  mut(a) := f(u8, i32(0));
  mut(b) := f(u64, i32(0));
  println(`${match(a.next(), .Some(z) => z, .None => i32(-1))} ${match(b.next(), .Some(z) => z, .None => i32(-1))}`);
});
export(main);
```

It printed `8 8`; `1 8` is right. A `generic(U)` parameter and a `coro` body
did the same.

A clause declared on such a function did not run:

```yo
{ println } :: import("std/fmt");
f :: (fn(generic(U : Type), t : U, d : i32, ensures(yields(g, v => (v > d)))) -> (g : Impl(Iterator(Item := i32))))(
  gen({ d }() => {
    yield(d);
  })
);
main :: (fn() -> unit)({
  mut(it) := f(true, i32(0));
  println(`${match(it.next(), .Some(z) => z, .None => i32(-1))}`);
});
export(main);
```

It printed `0` and exited 0; the first item breaks `v > d`. With a solver the
module is refuted; without one nothing said so.

A body that calls a function with the parameter did not compile at all: the C
held `/* Error: no C function name for func value … */`.

## Root cause

A generator's type is made once per instance and holds the body codegen emits
(`_gen_type_for`, `src/evaluator/builtins/gen.yo`). The instance key was the
expression's position, the capture struct and the item type. A body may depend
on a type or `comptime` parameter that none of the three mentions, so two
specializations had one key: the second took the first one's type and body.

The verifier's trial of a generic function's body (`_trial_eval_fn_body`,
`src/evaluator/calls/function-type.yo`) evaluates the body as written, before
the per-step checks are spliced in, and before any call specializes the
function. It took the key first, so the instance that runs had no checks, and
a call of `U` inside it had no concrete callee.

## Fix

The key also holds the id of the function specialization being evaluated
(`enclosing_instance`, `src/evaluator/context.yo`), and so does the key of a recursive call's generator.
The trial is no specialization, so its type is its own.

Tests: `tests/generic-suspendable-instances.test.yo`,
`tests/cli-cases/contracts-runtime-yields-on-a-generic-function`.

The same hole in closures is
[2026-12-22-a-closure-two-instances-of-a-generic-function-return-is-one-closure.md](2026-12-22-a-closure-two-instances-of-a-generic-function-return-is-one-closure.md).
