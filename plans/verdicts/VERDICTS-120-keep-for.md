# VERDICTS-120 — keep `for`: the verifier's `for` coverage grows, the loop form does not shrink (design advisor Fable 5.2, 2026-12-16)

Status: **Decided 2026-12-16 by the design advisor (Fable 5.2), on the maintainer's question above.** The decision lands in v0.2.91 as documentation only. The plan is [`VERIFIED_FOR_LOOPS`](../backlog/VERIFIED_FOR_LOOPS.md); the registry rows are `VERDICTS-120` and `VERIFIED_FOR_LOOPS.every-for-walks` in `plans/DECISIONS.tsv`. The advisor's review was read-only, of `origin/integ/v0290` at `06323fc7f`; nothing in the repository was edited by it. This record writes the ruling up as given and adds no design to it.

## The question

The maintainer's question, verbatim (2026-12-16):

> I start thinking if we should delete the "for" loop? Is having "while" loop enough? especially we need to support formal verification and "invariant" only works in "while" now?

and, on the coordinator's offer to ask the advisor: "Yes lets ask Fable".

## Ruling

1. **Keep `for`, with an unchanged surface.** There is no Iterator-only restriction (the parse-time desugar already goes through `into_iter()`/`next()`) and no mandatory invariant.
2. **Scope.** No `for` is outside the verifier's subset for being a `for`: an exact model for each known source and a sound weak model for any other `Iterator`. That is a family of PROVED_BY_DEFAULT's PD1, not a 0.3 gate.
3. **S6a and S6c need nothing from loops.** By DEFAULT_ON_VERIFICATION D11a item 6 a contracted body the walk cannot enter is `runtime-checked` and passes; S6c asks for a written spec, not a proof.
4. **Schedule.** The decision lands in v0.2.91, docs only. VF-1 (ranges) is a non-gating filler in v0.2.93 and slips to v0.3.1 without moving the freeze. VF-2 to VF-4 belong to PROVED_BY_DEFAULT stage B (v0.3.x). VF-5 is unscheduled.

## Corrections to the coordinator's reading

The question carried three premises that the tree contradicts.

- **`for(&xs, …)` verifies today.** Among the borrowed forms only `for(&mut xs, …)` is a subset error. Evidence: `tests/spec/fixtures/valid/for-produced.yo`, and `_for_term` in `src/verifier/vc.yo`, which unwraps the `__yo_imm(x)` the parse-time rewrite makes of the read walk.
- **A list `for` needs no invariant.** "The invariant is optional" (`docs/en-US/FORMAL_VERIFICATION.md` §Verified `for` loops). A `while` without one is a subset error, and only the generator `for` requires one (G15b).
- **A leading `invariant(...)` already parses in a `for` over any source**, a range included (`tests/spec/contracts-phase0.test.yo`, "invariant(...) leading a for body is the loop's invariant"). The gap is verifier coverage only, not syntax.

## Counts

| | `for(` | `while(` |
| --- | ---: | ---: |
| whole tree | 909 | 8,261 |
| `src/` | 379 | 5,626 |
| `std/` | 46 | 762 |
| `tests/` | 484 | 1,873 |

About 3,188 of `src/`'s `while` loops are `while(i < xs.len()` index loops. `std/` has 0 written invariants in 736 `while` loops (VERDICTS-111), and 95% of `std/` is outside the subset. `invariant` emits no code in any loop (`src/codegen/exprs/generation.yo:973` erases it).

## Decisive reasons

- **The limit is the subset, not the loop form.** `std/` has 0 written invariants in 736 `while` loops and 95% of it is outside the subset; deleting `for` would not move either number, and `invariant` emits no code in any loop.
- **`for` is the cheaper form to prove.** A list `for` owes no index-in-bounds, overflow, `decreases` or invariant. `produced(xs).len() <= xs.len()` is free, and the E0911 freeze (the body may not write the list it walks) is its frame. Deleting `for` adds those obligations to about 900 sites (SELF_VERIFICATION L7's territory).
- **Deleting `for` does not delete iteration.** Maps, sets, `&mut` walks and generator consumers would become a hand-written `while(true)` around `next()`.
- **Decided rows rest on it.** VALUES_AND_OWNERSHIP.39 and REMOVE_MACROS's "`for` … Stays"; `gen` ships in 0.3 with `for` its consumer.
- **Models write `for` by default** (AGENT_ONLY_POSITION); removing it would be churn in both doc languages, the pack and `yo explain`, before the 0.3 freeze.

## The other side

Not outweighing the above, and recorded so a later reader can weigh it again:

- One loop rule is simpler than two.
- The verifier reverse-engineers the desugar (`_for_expansion`).
- `src/` is 15:1 `while` over `for`.
- A proof that needs the position is worse in `for` today: `index_of` in `for-produced.yo` keeps a manual `i`. VF-1 fixes this for ranges.

## Scope by form

| Form | Model | Slice |
| --- | --- | --- |
| `for(xs)`, `for(&xs)` over a list variable | built (R2 task 4): ghost index, `produced(xs)`, optional invariant | none |
| `for(f(args))` over a generator | built (G15b): `yields` clauses, invariant required | none |
| ranges `a..b`, `a..=b`, `xs.indices()` | the `while` rule over the loop variable; implicit bounds; no invariant, overflow or `decreases` owed; the loop variable nameable in the leading invariant, reading as the next value (the end bound at exit), as in Dafny and Verus | VF-1 |
| `for(&mut xs, x => …)`, field-path sources (`&self.items`, 91 `src/` sites) | `x.* = v` a store at the ghost index; implicit: length unchanged, unvisited suffix equals the entry list; `produced(xs)` the written prefix | VF-2 (waits for the struct-field model) |
| any other `Iterator` | G15b's rule with no clauses: a fresh unconstrained item per step, an implicit `break` at the head, an invariant required as for `while`, `produced(it)` a ghost `Seq`; places the iterator holds `&mut` to are havoced at exit (from its origins) | VF-3 (makes PD1 true for `for`) |
| maps and sets | `produced(m)` a `Seq` of distinct entries, a permutation at exit | VF-4 (waits for SELF_VERIFICATION L4's map model) |
| coroutines | not a `for` source (resume loops are `while`; CV-1b) | none |
| async `Stream` | follows ASYNC_GENERATORS | none |

VF-5 (unscheduled): a trait-level iterator contract (Creusot's produces/completed), only if PD6's eval asks.

Stays a subset error: `produced(e)` outside a `for` over `e`; a body changing the list it walks; a non-list, non-range `for` inside a `lemma`/`law` proof (termination); a `for` in a `logic` body (the form rule); and, until PD1's weak encoding, an item sort outside the model.

## Two edges for S6a

- **D14 item 2a and D17.** A function with a clause that cannot run (`forall`, `seq_of`, a `logic` call) and an unwalkable `for` fails the build. This is the one place the gap forces a rewrite to `while`. Ranges are the common case, so VF-1 comes first.
- **A written `invariant` in a loop nothing walks is checked by nothing, silently** (`while` or `for`), and D17's list does not name it. Ruling: D17's census in v0.2.91 counts these loops and S6a's report names them per `runtime-checked` function; it is not a failure in 0.3. Filed as [`issues/questions/2026-12-16-a-written-invariant-in-a-loop-nothing-walks-is-checked-by-nothing.md`](../../issues/questions/2026-12-16-a-written-invariant-in-a-loop-nothing-walks-is-checked-by-nothing.md) with that recommendation.
- **Subset growth can turn a runtime-checked function into a refuted one**, since a loop with no invariant refutes its `ensures`. Each VF slice therefore carries a tree census. Ranges are rare (`std/` has one range `for`), so VF-1's risk is low.

## Not adopted, noted

A `yo fix` migration of `src/`'s index-`while` loops whose index is used only as `xs(i)` into `for(&xs, …)` removes an invariant and an index-in-bounds obligation per loop; it is an alternative to SELF_VERIFICATION L7's inference. It is noted under L7 in [`SELF_VERIFICATION`](../backlog/SELF_VERIFICATION.md) as a candidate and adopted by nothing.

## Edits this verdict made

`plans/backlog/VERIFIED_FOR_LOOPS.md` (new); one-line pointers from `PROVED_BY_DEFAULT.md` §8 and §9 stage B, `DEFAULT_ON_VERIFICATION.md`'s S5 row and `SELF_VERIFICATION.md`; `plans/ROADMAP.md` (the v0.2.93 row, the "final 0.3 surface" paragraph, lane E); `plans/DECISIONS.tsv` (two rows, `none`-baseline 32 to 33); `docs/en-US/FORMAL_VERIFICATION.md` and `docs/zh-CN/FORMAL_VERIFICATION.md` (the §Verified `for` loops text and the support table, stale against G15b and the read walk).
