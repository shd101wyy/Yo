# A call of a function returning `Option(Impl(Iterator(...)))` is an internal compiler error

**Severity:** S2 — a valid program that calls a function whose result is an `Option` of an opaque iterator (a
generator, `xs.iter()`) checks clean and then fails to compile with E1301; a `for` over the payload is E0610.

Found 2026-12-15 by lane `v90-gen-loan` (Claude Opus 5.5) while writing the `Option(Impl(Iterator))` twin of
`issues/fixed/2026-12-15-a-generator-functions-result-does-not-keep-its-mut-arguments-loan.md`. Reproduced on the
stage 1 of develop `6619f383e` built by the v0.2.88 seed.

## Reproducer

`issues/repros/2026-12-15-option-impl-iterator-result-e1301.yo`:

```yo
o :: (fn(n : i32) -> Option(Impl(Iterator(Item := i32))))(
  .Some(
    gen({ n }() => {
      yield(n);
    })
  )
);
main :: (fn() -> unit)({
  _q := o(i32(7));
});
export(main);
```

`yo check` accepts it; `yo compile`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

A `for` over the payload, `match(q, .Some(g) => { for(g, v => println(&v)); }, .None => ())`, is rejected first:

```text
error[E0610]: No method "into_iter" on Impl(Iterator): the type has no field or method with that name.
```

## Root cause (to confirm)

The call's type is `Option(Impl(Iterator(Item := i32)))` with the payload's `SomeT` unresolved: the call site stamps
the callee body's type as the resolution of a TOP-LEVEL opaque result only (`_evaluate_funcval_runtime_call`,
`src/evaluator/calls/function.yo`, "For functions returning a plain Impl(...)"), so nothing tells codegen which
generator the payload holds, and the E0610 shows the payload's bound read without its `Item`. The shape is the one
`issues/fixed/an-option-of-an-io-async-future-is-judged-comptime-only.md` fixed for a future.

When it is fixed, check the ABI too: `_result_may_point_into_params` (`src/types/utils.yo`) passes a `&T` parameter
by pointer for a top-level opaque result only, so a generator inside `Option(...)` that captures a `&T` parameter
would hold a pointer to the callee's by-value copy of the referent.

## Test

`tests/generators.test.yo`: a run-time test that calls such a function and walks the payload (today only the
check-time E0911 tests use `_maybe_push_len`).
