# VERDICTS-123 — a loop's clauses are written in its head (maintainer, with Fable 5.2, 2026-12-19)

Status: **Decided 2026-12-19 by the maintainer. Landed in v0.2.91** as the one code PR of §Plan: ruling 5's error is E0949, and ruling 8's "does not fit" is read from the source, since `yo fmt` has no line width (a head broken across lines is written one argument per line; a head on one line stays). The registry row is `VERDICTS-123.loop-clauses-in-the-head` in `plans/DECISIONS.tsv`. It amends one sentence of [`VERDICTS-120`](VERDICTS-120-keep-for.md) ("a leading `invariant(...)` in its body is the loop's invariant") and nothing else of it: `for` stays, and what the verifier proves about a loop does not change.

Fact base: `origin/develop` at `2d03ae27d7`. **M** marks a figure counted for this document.

## The question

The maintainer, on the example in [`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) §3, verbatim (2026-12-19):

> I see in your PROOF_KERNEL.md code examples, the "invariant" and "decreases" are written inside the "while" loop body {...}. I wonder if we should ma[k]e it part of while arg, so we write it as while(cond, step, invariant(v1, ...), decreases(d1, ...), body) for example, like our requires and ensures in function params

then, on the `for` loop, whose invariant may name the variable its body binds:

> For the "for" can we just make it for(0..n, invariant(acc == f(i)), i => ...)

and, on the recommendation to do both loops in one change: "Yes please. Lets open a PR for that design decision. And lets do it as early as possible. See if we can do it now at v0.2.91".

## Ruling

1. **A loop's clauses are arguments of the loop, between what it runs over and its body.** The body is always the last argument.

   ```yo ignore
   while(cond, body)
   while(cond, step, body)
   while(cond, [step,] [invariant(p1, p2, …),] [decreases(m),] body)

   for(source, binder => body)
   for(source, invariant(p1, p2, …), binder => body)
   ```

2. **The order is fixed, and each clause is written at most once**: `invariant` before `decreases`, as a function's clauses have one order. Another order is an error that names the right one.
3. **A `for` takes `invariant` only.** A list or range `for` owes no measure, and a `for` over any other source inside a `lemma` or `law` stays a subset error (VERDICTS-120). `decreases` in a `for` head is an error.
4. **A `for` clause may name what the binder binds.** `for(xs.indices(), invariant(acc == f(i)), i => …)` reads `i` before `i =>` binds it, as `ensures(r == …)` reads the `r` that `-> (r : T)` binds after it. What the name means there is VERDICTS-120's and unchanged: the next value for a range (the end bound at exit); a list walk speaks through `produced(xs)`.
5. **A name in a `for` clause that both the binder and an enclosing scope bind is an error.** The compiler would read the binder's; a person reading left to right would read the outer one. The fix is to rename one of them. A `while` clause has no binder and reads the enclosing scope.
6. **The body form is deleted, not kept beside the new one.** `invariant(...)` or `decreases(...)` as a statement, anywhere, is an error whose text shows the head form. `yo fix --loop-clauses` moves a body's leading `invariant(...)`, and a `decreases(...)` that follows it, into the head.
7. **The meaning does not change.** The invariant holds at the head of the loop: on entry and after each turn. The obligations keep their names (`loop-invariant-entry`, `loop-invariant-iterate`, `loop-invariant-continue`, `loop-variant-nonneg`, `loop-variant-decreases`, `loop-variant-continue`). A `while` the verifier walks still needs an invariant, and a list `for` still needs none. The verifier walks the two-argument `while` only (`src/verifier/vc.yo` matches `while` with two arguments), so a `while` with a `step` accepts the clauses and stays outside the subset, as it is today.
8. **The formatter breaks a loop head that does not fit, one argument per line**, as it breaks a function's parameters. A head that fits stays on one line with the body's `{` on it.

Before and after, from `tests/spec/fixtures/valid/loop-decreases.yo` and `for-produced.yo`:

```yo
// before
while(i < n, {
  invariant(i >= i32(0), i <= n);
  decreases(n - i);
  i = (i + i32(1));
});
for(&xs, x => {
  invariant(i == produced(xs).len(), found == xs.len());
  i = (i + usize(1));
});
```

```yo
// after
while(i < n, invariant(i >= i32(0), i <= n), decreases(n - i), {
  i = (i + i32(1));
});
for(&xs, invariant(i == produced(xs).len(), found == xs.len()), x => {
  i = (i + usize(1));
});
```

## Decisive reasons

- **The clause is not a statement.** It does not run where it is written. It holds at the head, the final test of the condition included, where no statement of the body is reached. The rule "`invariant(...)` is the first statement of the body, and anywhere else is an error" (`.github/instructions/yo-syntax.instructions.md`; `_enforce_loop_invariant_placement` in `src/evaluator/exprs/while.yo`) exists to make a statement behave like part of the head.
- **One rule for where a clause goes.** `requires`, `ensures` and a function's `decreases` are in the function's head. A loop's clauses in the loop's head make that the rule for every clause.
- **The step form reads correctly.** In `while(cond, step, body)` the invariant has to hold again after the step, since the step runs before the next test. `while(cond, step, invariant(…), body)` puts the clause after the step; a statement leading the body reads as if it came before it. The verifier does not walk that form yet (ruling 7), and when it does the surface will not need to change.
- **The forward name has a precedent.** `ensures` already names a result bound later in the same head, so ruling 4 adds no new kind of scope.
- **Models know the shape.** Dafny and Verus write `while c invariant I decreases D { … }`, and VERDICTS-120 already takes the meaning of a range's loop variable from those two.
- **It is cheap now and never cheaper.** `src/` and `std/` have no loop clause at all (M, below), so the seed reads none and the change needs one generation, not two. After the freeze it would need a deprecation that the tree's policy does not allow.
- **It fits what a clause becomes.** After PROOF_KERNEL K0 a clause that can run is checked at run time. Today `invariant` emits no code in any loop (VERDICTS-120, Counts). A clause in the head says where that check runs.

## The other side

Recorded so a later reader can weigh it again:

- VERDICTS-120 settled the body form for both loops three days ago, and the manual, the pack and 70 test files are written in it.
- A long invariant makes a long head. Broken one argument per line, the body sits two levels in, where today it sits one.
- Ruling 4 lets a name be read before the text that binds it. `ensures` does the same, and ruling 5 removes the case that could mislead.
- A statement can be commented out and moved with the lines around it; an argument cannot.

## Counts (M)

Counted with `grep -E '^\s*(invariant|decreases)\('` and by file, on the fact base.

| Where | Loop clauses written as statements |
| --- | ---: |
| `src/`, `std/` | 0 |
| `tests/` | 101 `invariant` statements in 70 files: 69 under `tests/spec`, and `tests/coroutines.test.yo`. `tests/internal/verifier-negative.test.yo` has more inside string literals |
| `docs/en-US`, `docs/zh-CN` | 10 mentions each, all in `FORMAL_VERIFICATION.md` |
| `.github/instructions` | 2, in `yo-syntax.instructions.md` |
| `pack/` | 0 |
| goldens and tables | `tests/generators/spec.tsv`, two `tests/cli-cases` goldens |
| `plans/`, `issues/` | 53 files; they are records and are not rewritten. Their blocks still parse, which is all CI asks of them |

## Plan

One PR, one generation. The seed compiles `src/` and `std/`, and neither has a loop clause, so nothing waits for a seed bump.

| Piece | Where |
| --- | --- |
| `for`: the clause argument, and its move into the `while` the loop desugars to | `_desugar_for_call` and `_fd_invariant_split` in `src/expr.yo` |
| `while`: the clause arguments, their order, and the error for a clause written as a statement | `src/evaluator/exprs/while.yo` (`_enforce_loop_invariant_placement`), `src/evaluator/exprs/dispatch.yo` |
| Ruling 5's error | the evaluator's `for` path; a new E-code with its `yo explain` text in both languages |
| The verifier reads the head | `_loop_annotations` in `src/verifier/vc.yo`; `_holds_decreases_statement` in `src/verifier/driver.yo` |
| Code generation skips the clause arguments | `src/codegen/exprs/generation.yo` |
| The formatter's rule for a loop head | `src/formatter.yo` |
| `yo fix --loop-clauses` | beside `--module-names` in `src/cli.yo`; it rewrites `.yo` files. The Markdown examples are few and are edited by hand |
| The sweep | the 70 test files, `tests/generators/spec.tsv`, the CLI goldens, `FORMAL_VERIFICATION.md` in both languages, `yo-syntax.instructions.md`, the pack's line on loops (`while(c, body)`), and the examples of the active plans (`PROOF_KERNEL`, `VERIFIED_FOR_LOOPS`) |
| CI | the `yo verify` steps over `tests/spec` run the seed today (`.github/workflows/test.yml`, "The `yo verify` steps below stay on the seed"). They move to stage 1 in the same PR, since the seed cannot read the new form |
| `AGENTS.md` | a row in "Reading historical documents": a clause leading a loop body is the head form |

Tests, each failing before and passing after: a `while` with each clause alone and with both, with and without a `step`; a `for` over a list and over a range; each error (a clause as a statement, a wrong order, a repeated clause, `decreases` in a `for`, ruling 5's name); the formatter's two shapes; `yo fix --loop-clauses` on a file.

Tier 1 for that PR: `yo build`, both `check`s, the changed `tests/spec` files through the tree binary, `tests/internal/verifier-negative.test.yo` and the files that import `src/expr.yo`'s desugar or `src/formatter.yo` (capped as usual), `scripts/cli-diff-test.sh`, `scripts/check-embedded-yo.sh`, fmt on the final head.

## What can make it miss v0.2.91

- Another lane's change to `_loop_annotations` or to the `for` desugar in the same days (D18's follow-ups, VF-1's first pieces). The PR rebases; the sweep is mechanical and is run again by `yo fix`.
- A CI step this document did not find that reads `tests/spec` or the manual's examples with the seed. It moves to stage 1 like the others.

Neither is a reason to keep both forms for a release. If the PR is not ready when v0.2.91 is cut, it lands whole in v0.2.92.
