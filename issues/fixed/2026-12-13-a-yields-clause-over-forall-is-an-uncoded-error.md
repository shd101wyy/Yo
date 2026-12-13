# A `yields` clause over `forall` is an uncoded error

**Severity:** S3. A misleading diagnostic: an error with no code, which says
the user wrote a ghost-only builtin outside a contract clause, for a predicate
that is inside one.

**Status: FIXED** (`v0288/yieldsfix`): such a clause is E0948, which says why nothing can
check it.

Found by Fable while probing for VERDICTS-118 (F13, probes `c4` and `c4b`).

## Symptom

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
evens :: (
  fn(n : i32, ensures(yields(g, v => forall((k : i32) => ((k < i32(0)) || (v >= i32(0))))))) -> (g : Impl(Iterator(Item := i32)))
)(
  gen({ n }() => {
    mut(i) := i32(0);
    while(i < n, {
      yield(i);
      i = (i + i32(2));
    });
  })
);
main :: (fn() -> unit)({
  for(evens(i32(5)), v => println(`${v}`));
});
export(main);
```

```text
$ yo compile tmp/fixme.yo
error: ghost-only builtin (legal only inside contract clauses, ghost(...) bindings, and 'logic' and 'lemma' bodies — it has no runtime semantics)
  --> tmp/fixme.yo:3:38
  |
3 |   fn(n : i32, ensures(yields(g, v => forall((k : i32) => ((k < i32(0)) || (v >= i32(0))))))) -> (g : Impl(Iterator(Item := i32)))
  |                                      ^^^^^^
```

The ordinary twin, `ensures(forall((k : i32) => ((k < i32(0)) || (r <= n))))`
on a function returning `r : i32`, compiles: the wrapper skips an `ensures`
that cannot run.

## Root cause

`splice_yields_checks` (`src/evaluator/builtins/gen.yo`) built an assert from
every `yields` clause without asking `ensures_is_runtime_checkable`, so the
`forall` reached run-time code inside the generator body and
`_reject_not_ghost_context` rejected it there, uncoded.

## Fix

The splice asks `ensures_is_runtime_checkable` of each clause's `P`. A clause
that cannot run is E0948, naming the part that cannot (`forall`, `exists`,
`ghost(...)`, a `logic` call): no `yield` can check it, and nothing proves a
`yields` clause until GENERATORS G15b. This follows VERDICTS-118 (amendment 3:
a clause no check reaches is E0948, never silence), so the clause is not
skipped as the ordinary twin is.

COROUTINES CV-1a extends the rule to the three per-step clauses on a `gen` or
a `coro` body (`_part_that_cannot_run`, `splice_yields_checks`): the message
names what would check the clause (`yield`, `resume` for `accepts`,
`completion` for `completes`), and nothing proves one until G15b and CV-1b.
After the proofs, DEFAULT_ON_VERIFICATION D14 decides: such a clause is
proved, or the build fails.

Tests: `tests/cli-cases/check-a-yields-clause-that-cannot-run-is-e0948`,
`tests/generators.test.yo` ("a yields clause no check reaches is E0948;
statements before the gen are checked"), and `tests/coroutines.test.yo` for
the coroutine forms.
