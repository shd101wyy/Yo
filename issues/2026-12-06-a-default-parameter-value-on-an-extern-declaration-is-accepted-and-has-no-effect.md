# A default parameter value on an `extern` declaration is accepted and has no effect

**Severity:** S3 — a `?=` default written on an `extern` parameter produces no diagnostic, and the call that leaves the parameter out fails with E0603, which names no default.

**Found by:** ALLOCATION_FREE_ASYNC AFA-6 (lane v85-afa6), while probing the
facts of `issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`.

## Reproducer

`tmp/fixme.yo`, checked with the v0.2.84 release binary (2026-12-06):

```yo ignore
pragma(Pragma.AllowUnsafe);
{ String } :: import("std/string");
extern("C", ext_age : (fn(name : String, (age : i32) ?= i32(18)) -> i32));
main :: (fn() -> unit)({
  _r := unsafe(ext_age(name : String.from("Alice")));
});
export(main);
```

The same default on a function defined in Yo passes `yo check`
(`docs/en-US/FUNCTIONS.md`, "Default parameter values").

## Observed

The declaration gives no diagnostic. The call fails:

```text
error[E0603]: Argument count mismatch: expected 2 arguments, got 1
  --> tmp/fixme.yo:5:16
   |
5 |   _r := unsafe(ext_age(name : String.from("Alice")));
   |                ^^^^^^^
help: run `yo explain E0603` for more information
```

`yo explain E0603` says that a parameter "declared with a default
(`(x : T) ?= v`)" may be left out, which is false here.

## Root cause

The per-parameter defaults are recorded when a `fn(...)` type is evaluated,
keyed by the type expression's id (`register_func_param_defaults`,
`src/evaluator/types/function.yo`), and re-keyed under a function value's id
when a Yo function value is made (`copy_func_param_defaults`, called from
`src/evaluator/calls/function-type.yo`). The argument count check reads them by
function value id (step 3 of `try_to_call_function_with_arguments`,
`src/evaluator/calls/helper.yo`: `get_func_param_defaults(__fvd11.*.*.func_id)`),
so every parameter of a callee with no function value counts as required. An
`extern` declaration makes no function value, so nothing re-keys its defaults,
and nothing at the declaration rejects a `?=` it will not honor.

## Next step

Decided by the maintainer 2026-12-07 (the question doc's `## Ruling`): the
default is honored at an `extern` call, `"C"` and `"Yo"` alike, by step D-1 in
v0.2.86, after the verifier fix D-0. No interim error is added in v0.2.85. A fix needs a test that fails before it and passes
after; none is added with this filing, because nothing is fixed yet.
