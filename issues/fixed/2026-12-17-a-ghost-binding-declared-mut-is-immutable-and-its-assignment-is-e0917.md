# A ghost binding declared `mut` is immutable, and its assignment is E0917

**Severity:** S3 — a diagnostic that sends the reader to a fix already made. `ghost(mut(g) := e)` is accepted and
the `mut` is dropped; a later `ghost(g = e2)` is then E0917 ("declared without `mut`") with the note "write
`mut(g)`" pointing at the binding that has it. The rule that applies is E0929: a ghost statement is a binding or a
lemma call.

Found by the Whiley/Why3 language-lessons study of 2026-12-16 (§10 finding 2, candidate WY4; probes `p2`, `p2b`,
`p2c`).

## Reproducer

```yo
pragma(Pragma.Verify);

count :: (fn(n : u32, requires(n < u32(1000)), ensures(r == n)) -> (r : u32))({
  mut(i) := u32(0);
  ghost(mut(steps) := u32(0));
  while(i < n, {
    invariant(i <= n, steps == i);
    i = (i + u32(1));
    ghost(steps = (steps + u32(1)));
  });
  i
});
```

`yo check tmp/fixme.yo` (stage 1 of `07483a2b6`):

```text
help: run `yo explain E0917` for more information

note: `steps` is declared here; write `mut(steps)` to make it mutable:
  --> tmp/fixme.yo:5:20
  |
5 |   ghost(mut(steps) := u32(0));
  |                    ^^
```

Without the assignment (`p2b`) the `mut` binding checks and verifies, so the `mut` is inert. With
`ghost(steps := u32(0))` (`p2c`) the assignment gives the same E0917 and the same advice, which cannot work either.

## Root cause

The parser's desugar (`_strip_mut_binders`, `src/expr.yo`) strips the `mut(...)` marker from every `:=`
binder, the one inside `ghost(...)` included, and records the binder site (`register_mut_binding`). An ordinary
binding asks `is_mut_binding` for that site; `evaluate_ghost` (`src/evaluator/builtins/contracts.yo`) never
did, and bound the name with every flag false (immutable), so the marker was silently dropped. `ghost(steps = …)` is not a binding, so it went to
`_evaluate_ghost_proof_step`, which evaluates the step before checking that it is a lemma call: the assignment's
own immutable-write check (E0917) fired first.

## Fix

- A ghost binding's left-hand side must be a plain name: a binder site the desugar recorded as `mut(g)`
  (`is_mut_binding`), or any non-name left-hand side, is E0929, "a ghost binding names one value and is never
  assigned". This is the study's recommendation for before the freeze: a `mut` that means
  nothing should not be accepted while its meaning may change later.
- `_evaluate_ghost_proof_step` rejects an assignment by its form, before evaluating it: E0929, "'ghost(...)' cannot
  assign". An assignment to regular state in a ghost statement (`ghost(x = 1)` with `mut(x)`) was already E0929
  after evaluation; it now gets the same message.
- `yo explain E0929`, `docs/{en-US,zh-CN}/FORMAL_VERIFICATION.md` and `yo-syntax.instructions.md` say a ghost
  binding is never assigned.

Ghost assignment as a feature (WY4: `ghost(g = e)` to a ghost binding declared `mut`, joining the loop's havoc set)
is not designed; if it is adopted, it relaxes both errors.

## Tests

`tests/internal/verifier-ghost.test.yo`: "a ghost binding takes a plain name — `ghost(mut(g) := e)` is E0929" and
"a ghost statement cannot assign — `ghost(g = e)` is E0929, not E0917", on the fixtures
`tests/spec/fixtures/negative/ghost-binding-declared-mut.yo` and `ghost-binding-assigned.yo`. Both fail before the
fix (the first loads cleanly; the second reports E0917).
