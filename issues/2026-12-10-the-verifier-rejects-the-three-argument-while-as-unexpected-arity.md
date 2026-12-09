# The verifier rejects the three-argument `while(condition, step, body)` as "while with unexpected arity"

**Severity:** S3 — a coverage gap, not a wrong answer: a function with a three-argument `while` is reported `outside-subset`, never proved or refuted, so it is a function the verifier says nothing about. 122 of std's functions with a loop are in that state once the earlier obstacles are cleared (census, 2026-12-10).

- Filed: 2026-12-10 (lane v87-census-docs, from the opaque-sorts census spike, `plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md` "Census spike results (2026-12-10)").
- Status: open.

## Reproducer

```yo
pragma(Pragma.Verify);

sum :: (fn(n : u32) -> (r : u32))({
  mut(i) := u32(0);
  mut(acc) := u32(0);
  while(i < n, i = (i + u32(1)), {
    invariant(i <= n);
    acc = acc;
  });
  acc
});
```

On develop `9349c6159`, seed `yo 0.2.86`:

```text
$ yo verify tmp/fixme.yo --std-path ./std
  n/a      fn@tmp/fixme.yo:13 [verify] — no contracts; body outside the verifiable subset: while with unexpected arity
```

(In the JSON, `outcome: "outside-subset"`, `subset_construct: "while with unexpected arity"`, `subset_source: "while(i < n, i = (i + u32(1)), begin(invariant(i <= n), acc = acc, ()))"`.) The language manual documents the form: `docs/en-US/SYNTAX.md`, "`while(condition, body)` or `while(condition, step, body)`"; the evaluator accepts both (`src/evaluator/exprs/while.yo`, `evaluate_while`: "Expected 2 or 3 arguments"; the step is `args[1]`, the body `args[2]`).

## Root cause

`_while_term` (`src/verifier/vc.yo:4252`) opens with

```yo ignore
if(args.len() != usize(2), {
  _fail_subset(ctx, String.from("while with unexpected arity"), e);
  return(Option(VcTerm).None);
});
```

and then reads the invariant block from `args.get(1)` and passes `args.get(0)` as the condition to `_loop_core`. The verifier models only the two-argument form. In the three-argument form the body is `args[2]`, and `args[1]` is a step that runs after the body on every iteration, including on the path a `continue` takes. Supporting it is therefore two changes, not one: the body is read from the last argument, and the step is walked (a) after the body's fall-through, before the back-edge obligation, and (b) at each `continue` site, before `_continue_obligations` proves the invariant at the head. `_continue_obligations` already does the same for a `for` loop (`ctx.loop_for_idx`: "a `for`'s continue still consumes the element: the head sees `idx + 1`"), which is the pattern to follow.

## Size

122 of the std functions with a loop use this form, among the 160 whose loop is the third obstacle once opaque sorts and uninterpreted callees are in (`research/opaque-spike/census-out.txt`, mode 2). A rewrite to the two-argument form by hand does not scale and changes style; the encoder is the place.

## Fix and test

Walk the step as above. The test, which fails before the fix and passes after: the reproducer plus a `tests/spec` pair, a three-argument `while` with a correct invariant over `i` and an `ensures` that needs it (expects `ok`), and the same with the step omitted from the invariant's preservation (a wrong invariant, expects `refuted`), and one with a `continue` before the step. Before the fix all three are `outside-subset`.
