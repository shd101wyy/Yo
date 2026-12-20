# A call's `requires` is refuted in a function with no contract, where the same index read is guarded

**Severity:** S2 — with the flip on and a solver present, a valid function with no contract of its own that
calls `ArrayList.remove`, `insert` or `swap` (also `swap_remove`, `drain`, `assume_init`) with an index it
cannot prove is `refuted` (rc=1, no hint), while the same operation spelled `xs(i)` compiles with "1 guard(s)
kept for a refuted domain" and the same source compiles solver-less. A valid program is refused on a machine
with a solver and accepted on one without. Found by the GLM-5.4 delta review's probes
(`~/Workspace/Yo-wt/v0273/reviews/GLM-S6A-DELTA-REVIEW-2026-12-19.md` §5), not from the delta: it is in the
flip (DEFAULT_ON_VERIFICATION S6a) and its D6 rule.

- Filed: 2026-12-19, by the `v91-s6a` lane, from the delta review's probes on the head `58451f6d9a` (`bin/yo-m5`).
- Status: FIXED (v0.2.91, `v0291/aorte` on S6a), see Fix below.

## Reproducer

`issues/repros/2026-12-19-a-calls-requires-refutes-in-a-function-with-no-contract.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");

drop_at :: (fn(xs : &mut ArrayList(i32), i : usize) -> unit)({
  _ := xs.remove(i);
});

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(3));
  drop_at(&mut xs, usize(0));
});
export(main);
```

`yo-m5 compile <file> --std-path ./std --skip-c-compiler --require-solver` (rc=1):

```text
  refuted  fn@p2-remove-unknown.yo:2 [verify+]
    fn@p2-remove-unknown.yo:2/requires#0: REFUTED  counter-example: i = #xffffffffffffffff, xs = (List_bv32_mk ((as const (Array (_ BitVec 64) (_ BitVec 32))) #x00000000) #xffffffffffffffff) (cached)
```

(From `/tmp/s6a-p2/p2-remove-unknown.yo`; the message names `<file>` as passed.) `yo-m5 verify <file> --std-path ./std` gives the same line, rc=1. The same source with `--skip-c-compiler` and no solver is rc=0. The same signature `xs.insert(i, i32(1))` and `xs.swap(i, j)` refute their `requires#0` (and `requires#1`) alike.

Controls, same head with the solver:
- `xs(i)` (`p1-index-unknown.yo`): rc=0, `ok fn@…:2 [verify+] — 0 obligation(s) proved; 1 guard(s) kept for a refuted domain`, `fn@…/index-in-bounds@…: REFUTED … (guard kept at run time; state the domain with requires(i < xs.len()))`.
- `if(i < xs.len(), { _ := xs.remove(i); })` (`p8-guarded-remove.yo`): rc=0.
- a caller whose parameter carries `requires(i < xs.len())` (`p2b-remove-with-requires.yo`): rc=0.

## Root cause

A call's `requires#N` obligation is emitted with no site: `_emit(ctx, \`requires#…\`, …, Option(GuardSite).None, …)`
(`src/verifier/vc.yo:10530-10531`). `automatic` requires `site.is_some()` (or a `refine#` label,
`src/verifier/vc.yo:2084`), so a call's `requires#N` is never `automatic`; D6's `guarded` needs `d.automatic &&
d.site.is_some()` (`src/verifier/driver.yo:1649`, `1662`), so a refuted call `requires` cannot be kept as a guard
and fails the run as a plain refutation, though an index read whose own guard keeps at run time passes.
45 language test files call these methods, all under `yo test`'s `--no-verify`, so no gate showed it.

## Fix

`site` stays `.None` (there is no guard to elide; the callee's entry assert stays and is never stripped):
`VcObligation` carries the clause as `requires_hint`, `_emit`'s `automatic` counts a `requires#N` whose
`no_fallback` is `.None` (the callee asserts the clause at entry) in a function with no contract, D6's
`guarded` is unchanged and covers that shape too, and the text/JSON report prints the hint in the caller's
names (`i < xs.len()`). A `requires#N` with `no_fallback` set (D17: a clause that cannot run or a lemma's)
stays written and still fails. Pinned by `tests/internal/verifier-negative.test.yo` (twins that refute,
flipped fixtures `ok` with the hint), `tests/internal/verifier-assumed.test.yo`,
`tests/internal/verifier-list-len.test.yo`, and the elision oracle fixture
`tests/spec/fixtures/elision/requires-call-kept-erase.yo` (erase keeps the callee's `requires failed` assert).
Manual: `docs/en-US/FORMAL_VERIFICATION.md` and `docs/zh-CN/FORMAL_VERIFICATION.md`, AoRTE; plan D6 in
`plans/backlog/DEFAULT_ON_VERIFICATION.md`; `plans/DECISIONS.tsv` row `DEFAULT_ON_VERIFICATION.D6-call-requires`.
