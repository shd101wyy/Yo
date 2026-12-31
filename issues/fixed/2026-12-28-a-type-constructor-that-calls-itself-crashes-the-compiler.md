# A type constructor that calls itself by name crashes the compiler

**Severity:** S2: the compiler dies with a segmentation fault and prints nothing.
**Status:** fixed in v0.2.96; the form with `recur` in v0.2.99: `issues/fixed/2026-12-25-a-compile-time-recur-called-from-a-function-body-is-an-internal-compiler-error.md`.
**Found:** 2026-12-28, on `try/batch3` 9e45aa1291, while testing local functions that call themselves.

```yo
{ println } :: import("std/fmt");
Nest :: (fn(comptime(n) : usize) -> comptime(Type))(cond((n == usize(0)) => i32, true => Option(Nest(n - usize(1)))));
main :: (fn() -> unit)({
  (a : Nest(usize(2))) = .Some(.Some(i32(7)));
  println(`nest ${match(a, .Some(.Some(v)) => v, _ => i32(0))}`);
});
export(main);
```

`yo compile` ends with `Segmentation fault` and no output. The same constructor defined in a block crashes too since
v0.2.96, when a block's function can name itself; before, it was E0401.

With `recur(n - usize(1))` in its place the program is refused: "Failed to infer enum variant type" at the
annotated binding. A function over values that recurses the same way (`pow(b, n - i32(1))`) works.

## Cause

The body is checked once with `n` unknown. Both arms of the `cond` are read then, and the call in the second one evaluated
the body again, with an `n` as unknown as before. Such a call, in the body of the function it calls and with arguments that
are all unknown, now gives an unknown type (`evaluate_comptime_fn_call`, `src/evaluator/calls/comptime-fn.yo`); the call
with a real `n` evaluates the body.

The same defect made `issues/fixed/2026-12-19-a-generic-recursive-constructor-over-a-type-parameter-runs-away-minting-structs.md`;
a recursion that has no end is `issues/fixed/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md`.

## Test

`tests/generic-instantiation-compat.test.yo`, "a type constructor over a count calls itself by name".
