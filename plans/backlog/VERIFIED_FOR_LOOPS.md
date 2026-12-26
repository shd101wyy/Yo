# Verified `for` loops: every `for` walks

> **Amended 2026-12-19 (maintainer; [`VERDICTS-123`](../verdicts/VERDICTS-123-loop-clauses-in-the-head.md)):** a loop's clauses are written in the loop's head, `while(c, invariant(…), decreases(…), body)` and `for(src, invariant(…), x => body)` (landed in v0.2.91). What is proved about a loop did not change.

**Status: DECIDED 2026-12-16 ([`VERDICTS-120`](../verdicts/VERDICTS-120-keep-for.md)) — backlog; the decision is documentation in v0.2.91, VF-1 slipped from v0.2.93 to v0.3.1 (it does not move the freeze; it lands while CI's Z3 can judge a new rule of the walk, before PROOF_KERNEL K4 replaces `encode.yo`, or else after K5), VF-2 to VF-4 belong to [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) stage B (v0.3.x), VF-5 is unscheduled.**
The maintainer asked whether `for` should be deleted, since `invariant` seemed to work only in `while`; the design advisor (Fable 5.2) ruled that `for` stays. This plan is the verifier side of that ruling: which `for` sources the verifier walks, and the order in which the gaps close. Nothing here changes the language surface. Registry row: `VERIFIED_FOR_LOOPS.every-for-walks` in `plans/DECISIONS.tsv`.

## 1. The decision

`for` is kept, unchanged: no Iterator-only restriction (the parse-time desugar already goes through `into_iter()`/`next()`) and no mandatory invariant. The verifier's coverage of `for` grows until no `for` is outside the subset for being a `for`: an exact model for each known source, and a sound weak model for any other `Iterator`. That is a family of PROVED_BY_DEFAULT's PD1 ("The size of PD1", §8), not a 0.3 gate, and S6a and S6c need nothing from it: a contracted body the walk cannot enter is `runtime-checked` and passes (DEFAULT_ON_VERIFICATION D11a item 6).

What is true today, in the tree:

- The list `for`, `for(xs, x => …)` and `for(&xs, x => …)`, verifies as a `while` over a ghost index. `ForFrame` and `_for_term` in `src/verifier/vc.yo` build it; `_for_term` unwraps the `__yo_imm(x)` that the parse-time rewrite makes of the read walk, so `for(&xs, …)` is covered (`tests/spec/fixtures/valid/for-produced.yo`).
- A list `for` owes no invariant, index-in-bounds, overflow or `decreases` obligation of its own: `produced(xs).len() <= xs.len()` is implicit and the E0911 freeze (the body may not write the list it walks) is its frame. A `while` without an invariant is a subset error.
- The `for` over a generator verifies under G15b and requires an `invariant(...)` clause.
- An `invariant(...)` clause in a `for` head parses and type-checks for every source, with the binder's names in scope (`tests/spec/contracts-phase0.test.yo`, over a range, a list and a map); what is missing is the verifier's walk of the source, not the syntax.
- `for(&mut xs, …)`, a range, `xs.indices()`, a field-path source, a map or set and any other `Iterator` are subset errors today.
- Since v0.2.95 an `invariant` that can run is checked at the head of its loop, whether or not the verifier walks it (`PROOF_KERNEL.invariant-runs`). One that cannot run, in a loop nothing walks, is checked by nothing and counted `unchecked` ([`the question`](../../issues/questions/2026-12-16-a-written-invariant-in-a-loop-nothing-walks-is-checked-by-nothing.md)).

Counts, from the ruling: 909 `for(` against 8,261 `while(` (`src/` 379 against 5,626, `std/` 46 against 762, `tests/` 484 against 1,873); about 3,188 of `src/`'s `while` loops are `while(i < xs.len()` index loops.

## 2. The models

| Form | Model | Slice |
| --- | --- | --- |
| `for(xs)`, `for(&xs)` over a list variable | built (R2 task 4): ghost index, `produced(xs)`, optional invariant | none |
| `for(f(args))` over a generator | built (G15b): `yields` clauses, invariant required | none |
| ranges `a..b`, `a..=b`, `xs.indices()` | the `while` rule over the loop variable; implicit bounds; no invariant, overflow or `decreases` owed; the loop variable nameable in the loop's `invariant(...)` clause, reading as the next value (the end bound at exit), as in Dafny and Verus. The run-time check of such a clause stands at the start of each turn and says nothing at the exit, so at the exit VF-1 owes the clause and may not take it as checked | VF-1 |
| `for(&mut xs, x => …)`, field-path sources (`&self.items`, 91 `src/` sites) | `x.* = v` a store at the ghost index; implicit: length unchanged, unvisited suffix equals the entry list; `produced(xs)` the written prefix | VF-2 (waits for the struct-field model) |
| any other `Iterator` | G15b's rule with no clauses: a fresh unconstrained item per step, an implicit `break` at the head, an invariant required as for `while`, `produced(it)` a ghost `Seq`; places the iterator holds `&mut` to are havoced at exit (from its origins) | VF-3 (makes PD1 true for `for`) |
| maps and sets | `produced(m)` a `Seq` of distinct entries, a permutation at exit | VF-4 (waits for SELF_VERIFICATION L4's map model) |
| coroutines | not a `for` source (resume loops are `while`; CV-1b) | none |
| async `Stream` | follows [`ASYNC_GENERATORS`](ASYNC_GENERATORS.md) | none |

## 3. The slices

| Slice | Content | Schedule | Prerequisite |
| --- | --- | --- | --- |
| **VF-1** | Ranges and `xs.indices()`, per §2: a `for` over `a..b`, `a..=b` or `xs.indices()` verifies with no invariant owed for its bounds, and its loop variable may be named in the loop's `invariant(...)` clause | v0.2.93, as filler and not a gate; slips to v0.3.1 without moving the freeze | none; ranges are the common case behind D14 item 2a's failure, so this comes first |
| **VF-2** | The `&mut` walk and field-path sources | PROVED_BY_DEFAULT stage B (v0.3.x) | the struct-field model (SELF_VERIFICATION) |
| **VF-3** | Any other `Iterator`, the weak model: a fresh item per step, an implicit `break` at the head, an invariant required, `produced(it)` a ghost `Seq`, the iterator's `&mut` places havoced at exit | stage B | VF-1; PD1's weak encoding for an item sort outside the model |
| **VF-4** | Maps and sets: `produced(m)` a `Seq` of distinct entries, a permutation at exit | stage B | SELF_VERIFICATION L4's map model |
| **VF-5** | A trait-level iterator contract (Creusot's produces and completed) | unscheduled | only if PROVED_BY_DEFAULT PD6's eval asks |

**Each VF slice carries a tree census.** Subset growth can turn a runtime-checked function into a refuted one: a loop with no invariant refutes its `ensures`, and a function that was `runtime-checked` because its `for` was unwalkable becomes `ok` or refuted once the walk enters it. A slice lands with a count of the functions in `std/`, `src/` and `tests/` whose outcome changes, and the new refutations are fixed or baselined in the same change. Ranges are rare (`std/` has one range `for`), so VF-1's risk is low.

Two edges for S6a (DEFAULT_ON_VERIFICATION D14 item 2a and D17), from the ruling:

- A function with a clause that cannot run (`forall`, `seq_of`, a `logic` call) and an unwalkable `for` fails the build. This is the one place the gap forces a rewrite to `while`, and VF-1 is first for it.
- A written `invariant` that cannot run, in a loop nothing walks, is checked by nothing, for `while` and `for` alike. D17's census in v0.2.91 counts these loops and S6a's report names them per `runtime-checked` function; it is not a failure in 0.3.

## 4. What stays a subset error

- `produced(e)` outside a `for` over `e`;
- a body that changes the list it walks;
- a `for` over a non-list, non-range source inside a `lemma` or `law` proof (termination);
- a `for` in a `logic` body (the form rule);
- until PD1's weak encoding, an item sort outside the model.

Coroutines are not a `for` source and stay `while` loops; an async `Stream` follows ASYNC_GENERATORS.

## 5. Not adopted, noted

A `yo fix` migration of `src/`'s index-`while` loops whose index is used only as `xs(i)` into `for(&xs, …)` would remove an invariant and an index-in-bounds obligation per loop, as an alternative to SELF_VERIFICATION L7's inference. It is noted in [`SELF_VERIFICATION`](SELF_VERIFICATION.md) and adopted by nothing.

## 6. Tests

Existing: `tests/spec/contracts-phase0.test.yo` (the `invariant(...)` clause of a `for` head, over a range, a list and a map), `tests/spec/fixtures/valid/for-produced.yo` (the list walk, `break`, `continue`), `tests/for-read-walk.test.yo` (the read walk `for(&xs, …)` and its E0911, E0908 and E0912 rules). Each VF slice adds its own valid and refuted fixtures under `tests/spec/fixtures/` and its census line.
