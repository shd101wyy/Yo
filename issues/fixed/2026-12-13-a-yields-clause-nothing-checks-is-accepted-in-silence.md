# A `yields` clause nothing checks is accepted in silence

**Severity:** S2. A stated contract is never checked: a generator that
violates its `yields` clause runs to the end with exit 0, and for one shape
`yo verify` says the clause is an assert at each `yield`.

**Status: FIXED** (`v0288/yieldsfix`): the body may bind locals before its `gen`
expression and is checked; a `yields` clause inside another expression is
E0948. COROUTINES CV-1a generalizes the fix to the three per-step clauses
(`yields`, `accepts`, `completes`) on a `gen` or a `coro` body, and makes a
clause on a hand-written coroutine E0948. A hand-written iterator's `yields`
clause stays outside the verifier's subset (G15b: a consumer of its result
assumes nothing).

Found by Fable while probing for VERDICTS-118 (F14, probes `f1`, `f2` and `f3`).

## Symptom

Three shapes of G15a's `yields(g, v => P)` (#2454) were accepted, and no check
reached the clause.

A body that binds a local before its `gen` expression (`tmp/fixme.yo`):

```yo
{ println } :: import("std/fmt");
nonnegative :: (fn(n : i32, ensures(yields(g, v => (v >= i32(0))))) -> (g : Impl(Iterator(Item := i32))))({
  k := n;
  gen({ k }() => {
    mut(i) := i32(0);
    while(i < k, {
      yield(i32(1) - i);
      i = (i + i32(1));
    });
  })
});
main :: (fn() -> unit)({
  for(nonnegative(i32(3)), v => println(`${v}`));
});
export(main);
```

```text
$ yo compile tmp/fixme.yo -o fixme && ./fixme; echo rc=$?
1
0
-1
rc=0
$ yo verify tmp/fixme.yo
  subset   fn@tmp/fixme.yo:2 [verify+] — cannot verify: a `yields` clause: proving it is GENERATORS G15b (v0.2.89); without `Pragma.Verify` it is an assert at each `yield`
```

A clause inside a conjunction, `ensures((n >= i32(0)) && yields(g, v => (v >= i32(0))))`
over the same one-expression `gen` body, printed `1 0 -1` and exited 0 too.

The third shape, `f1`, puts the clause on a function that returns a
hand-written iterator. G15a accepted it by design and reported it outside the
verifier's subset; it still is (below).

## Root cause

`splice_yields_checks` (`src/evaluator/builtins/gen.yo`) found the generator
with `_body_gen_call`, which took a body of exactly one expression: a `gen`
call, or a block holding only one. A block with a statement before the `gen`
got no splice. The verifier's report asked a different question,
`_tail_is_gen` in `src/verifier/driver.yo` (the body *ends* in `gen`), so it
promised an assert the splice never made.

The splice collected only an `ensures` argument that is itself
`yields(...)`. One inside `&&` was collected by nothing: the ordinary
`ensures` wrapper skips the whole argument, since `yields` is ghost-only and
the argument cannot run, and no `yield` saw it.

## Fix

- `_body_suspendable_tail` (`_body_gen_call` in the first fix) finds the `gen`
  or `coro` call the body ends in, through the last statement of a block at
  any depth, and the statements before it; the splice rebuilds that tail
  (`_rebuilt_tail`). The `old(...)` snapshots are bound on entry, before the
  body's first statement. The verifier asks the same question (`_tail_is` in
  `src/verifier/driver.yo`).
- A body that `return`s before its `gen` or `coro` expression would hand out
  a result no check reaches: E0948.
- A per-step clause (`yields`, `accepts`, `completes`) anywhere inside an
  `ensures` argument other than the whole argument, or inside another
  clause's predicate, is E0948, with the help
  `ensures(A, yields(g, v => P))`.
- A coroutine clause on a function whose body does not end in a `coro`
  expression is E0948 (VERDICTS-118 amendment 3): its help says a
  hand-written coroutine states its contract on its `resume`.

A hand-written iterator's result (probe `f1`) is unchanged: G15a's design
reports it outside the verifier's subset, G15b makes a `for` or a `next()` over
it assume nothing
(`issues/fixed/2026-12-14-a-consumer-assumes-a-hand-written-iterators-yields-clause.md`),
and SE Generation B (F4) makes it fail the build.

A clause that cannot run is E0948 as well:
`issues/fixed/2026-12-13-a-yields-clause-over-forall-is-an-uncoded-error.md`.

Tests: `tests/cli-cases/contracts-runtime-yields-checks-after-a-statement`,
`tests/cli-cases/check-a-yields-clause-inside-a-conjunction-is-e0948`,
`tests/generators.test.yo` ("a yields clause no check reaches is E0948;
statements before the gen are checked"),
`tests/internal/verifier-assumed.test.yo` (`yields-hand-written` is a
`subset-error`) and
`tests/coroutines.test.yo` for the coroutine forms.
