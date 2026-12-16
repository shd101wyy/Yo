# Should Yo have generators, built on allocation-free async frames?

**Kind:** design question — an open decision, not a defect. Filed 2026-11-28 with the adoption of VERDICTS-96 (§3), from [`plans/reference/ERRORS_AS_VALUES.md`](../../plans/reference/ERRORS_AS_VALUES.md). Not to be decided before AFA-7 and E-5, so v0.2.86 at the earliest (moved from v0.2.88 on 2026-12-01).

Design: [`plans/backlog/GENERATORS.md`](../../plans/backlog/GENERATORS.md) (VERDICTS-97).

## The question

VERDICTS-95's audit of real effect handlers found one clearly valuable use: generators, a `gen` block that `yield`s and a `for` over it. std hand-writes 84 `next` state machines (34 in the prelude); a generator written today with a task and a capacity-1 channel costs about 580 ns per item against 0.9 ns for a hand-written `Iterator` (VERDICTS-95 §1, probes `g01a`/`g01b`). Rust's `gen` blocks are still unstable.

With `ctl` and `unwind` deleted (VERDICTS-96), should Yo add generators as a feature of their own, lowered to the frames ALLOCATION_FREE_ASYNC builds?

## What it needs and what it does not

- It needs the AFA frame protocol (AFA-3, and AFA-7's deletion of the cell fallback), origins and second-class closures for a borrow across a `yield` (REFERENCES_AND_ORIGINS O5, O10; BORROW_CHECKER_COMPLETENESS P4), and a delimiter expression.
- It needs no handler record, no capability and none of today's `ctl`/`unwind` machinery.
- `yield` is a high-prior idiom for models, and Dafny's `yield ensures` is a known contract form, so a generator can enter the verifier with a contract on day one.
- `plans/archive/CAPABILITIES_AND_HANDLERS.md` §5 (handlers on frames, the typing rules T1–T9) is the design record to start from. A handler that names its continuation is not part of this question: it has the lowest prior, no verification story and no program in the tree that asks for it.

## Entry condition

VERDICTS-95's H-0 restricted to generators: an executable model of the typing rules with a negative corpus, the benchmarks against a hand-written `Iterator`, and an authorship eval (models writing generators against hand-written iterators), plus a contract form for `yield`.

## Recommendation

Do not decide now. Reopen after AFA-7 and E-5 have landed (v0.2.86, moved from v0.2.88 on 2026-12-01 when the maintainer asked for `gen` in 0.3; the model, benchmark and eval conditions stay hard gates) and run the entry condition above. Adopt generators if the model is sound, a generator costs no more than its hand-written `Iterator` in time and allocations, and the eval shows models write it more reliably. Until then std keeps hand-written iterators.

## Verdict

**Adopted 2026-12-08 (VERDICTS-100): Yo adds generators, lowered on the frame code of ALLOCATION_FREE_ASYNC.** Of the entry condition, the model is sound (120 of 120 corpus rows) and AFA's frame code is shareable. The other two are gates on G-1's merge, measured on its own build: the compiler benchmarks ([`GENERATORS`](../../plans/backlog/GENERATORS.md) §9.2) and the authorship eval's gate run (§9.3: G6 on an owned source, correctness no worse than a hand-written `Iterator`, at most 0.80 of its lines). If a gate fails after its one repair round, G-1 does not merge, v0.3.0 ships errors as values and allocation-free async, `gen` and `coro` move to v0.3.x, and this question stays open with the numbers. *(Void: the maintainer amended this on 2026-12-08, the same day. `gen` and `coro` ship in 0.3 before v0.3.0; a gate miss is more repair rounds, and a slip moves the freeze and v0.3.0. See VERDICTS-100, "Amended 2026-12-08".)*
