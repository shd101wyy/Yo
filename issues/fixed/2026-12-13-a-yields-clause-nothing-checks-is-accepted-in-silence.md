# A `yields` clause nothing checks is accepted in silence

**Severity:** S2. A stated contract is never checked: a generator that
violates its `yields` clause runs to the end with exit 0, and for one shape
`yo verify` says the clause is an assert at each `yield`.

**Status: FIXED** (`v0288/yieldsfix`): the body may bind locals before its `gen`
expression and is checked; a `yields` clause inside another expression is
E0948.

Found by Fable while probing for VERDICTS-118 (F14, probes `f2` and `f3`).

## Symptom

Two shapes of G15a's `yields(g, v => P)` (#2454) were accepted, and no check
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

- `_body_gen_call` finds the `gen` call the body ends in, through the last
  statement of a block at any depth, and the splice rebuilds that tail
  (`_with_tail_gen`). The `old(...)` snapshots are bound on entry, before the
  body's first statement. The verifier asks the same predicate,
  `yields_body_ends_in_gen`.
- A body that `return`s before its `gen` expression would hand out a
  generator no check reaches: E0948.
- A `yields(...)` anywhere inside an `ensures` argument other than the whole
  argument is E0948, with the help `ensures(A, yields(g, v => P))`.

A hand-written iterator's result (probe `f1`) is unchanged: G15a's design
reports it outside the verifier's subset, and SE Generation B (F4) makes it
fail the build.

Tests: `tests/cli-cases/contracts-runtime-yields-checks-after-a-statement`,
`tests/cli-cases/check-a-yields-clause-inside-a-conjunction-is-e0948`, and
`tests/generators.test.yo` ("a yields clause no check reaches is E0948;
statements before the gen are checked").
