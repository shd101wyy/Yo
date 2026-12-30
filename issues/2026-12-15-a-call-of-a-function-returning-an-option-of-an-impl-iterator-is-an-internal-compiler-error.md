# A call of a function returning `Option(Impl(Iterator(...)))` is an internal compiler error

**Severity:** S3 — a wish since 2026-12-30: a result type that holds an `Impl(...)` inside another type is refused with E0644, and this
document says what the compiler needs to accept it. Before that it was an S2: `check` accepted the program and `compile` ended in E1301.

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

## Status (2026-12-16, lane v91-s2-gen): open, wider than a generator

Reproduced on a stage 1 of `ad2f6e172` and on one of `06323fc7f` + the lane's other fixes. It is not specific to
generators. Any payload fails the same way, for example `.Some(i32(0) .. n)` (`tmp/b1c.yo` in the lane's worktree is
E1301). A probe at the call site (`_evaluate_funcval_runtime_call`) printed the callee body's type for the
reproducer:

```text
ret=Option(Impl(Iterator)) body=Option(Impl(Iterator)) regft=fn(n : i32) -> Option(Impl(Iterator))
```

The body's type is the declared result itself. `.Some(gen(...))` evaluated against the expected
`Option(Impl(Iterator(...)))` is typed as that expected enum, and the payload's concrete type is not kept anywhere
the call can read it. So the root cause above is one layer short. Stamping nested resolutions at the call has
nothing to stamp from. A fix needs all five of these:

1. a constructor (an enum variant, a struct literal, a tuple) evaluated against an expected type that holds an opaque
   `Impl` SomeT records its argument's type as that SomeT's resolution in the value's type (`t_with_resolution`);
2. the definition-time stamp in `src/evaluator/calls/function-type.yo` ("When the declared return type is a SomeType
   (Impl(...)) with no resolution"), which handles a top-level SomeT only, re-registers the function type with each
   nested opaque position resolved;
3. the call-site stamp in `src/evaluator/calls/function.yo` ("For functions returning a plain Impl(...)") does the same
   at each nested position, so the payload a `match` binds has the hidden type (this also clears the E0610 on
   `for(g, …)`);
4. the rule that every `return` of one function gives an `Impl` the same concrete type (`src/evaluator/exprs/begin.yo`)
   applies per nested position, and a `.None` arm, which fixes no position, agrees with any;
5. the ABI note above: `_result_may_point_into_params` (`src/types/utils.yo`) reads only a top-level opaque result.
   `_opaque_result_ids` already walks the nested positions and can decide it.

This is more than a day's work at this lane's build cost (about 55 minutes a stage 1 on the shared box), so it is
left open. Workarounds: return the generator itself (`-> Impl(Iterator(...))`) and signal absence
some other way, or box it: `-> Option(Box(Dyn(Iterator(Item := i32))))` with `.Some(dyn(Box.new(gen(…))))` compiles,
and a `for` over the payload walks it.

## The lowered body (2026-12-30)

`check` accepts the body, and nobody drops the payload in it: the local that a `match` binds is typed by an `Impl(...)` with nothing
behind it. Rule V8 of the validator of lowered bodies leaves such a local out (`_hides_unknown`, `src/evaluator/yir-build/build.yo`),
and the body is counted `skipped: unresolved Impl`. With the payload's type known the rule judges the local as any other. Test with a payload
that has a `Drop`. With an `Impl(Fn(...))` payload the same gap is no internal error but a wrong program: `issues/fixed/2026-12-30-a-function-that-returns-an-option-of-an-impl-fn-calls-its-captured-value-as-code.md`.
