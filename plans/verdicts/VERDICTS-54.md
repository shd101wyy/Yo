# VERDICTS-54 — R3 narrowed: CONFIRMED; in v0.2.77 only if READY by Nov 13 08:00

**Binding, 2026-11-11.** Develop `13aa6abe0`, R3 `6067de7de`. Probes: `fable/probe-54/` (p3f = develop + gap 3; r3k = R3).

**Q1. Sound; it is what VERDICTS-25 Q2 already says.** `self : Self` on `impl(&C, …)` has slot `&C`. `Self` there is a written reference, not a binder: nothing specializes, so VERDICTS-23 R3 does not apply. Rule: `ValueSlot` only for a by-value slot whose declared type is a non-`Self` binder that becomes a reference. A slot already a reference at definition (`Self` in `impl(&C)` / `impl(generic(T), &T)`, an alias) and every `Self`-typed parameter stay `Reference`. Key it on the declaration, not the construction path: `t_slot` builds none, and re-evaluated specializations (`helper.yo:5778`) count beside `_subst_slot_at`. unwrap, `id(ra)`, `store_g` and `_sm_same` have only `T` slots: still closed.

Holes, measured:

- q1, bare-variable blanket, `self : Self` at `T := &Bag`: develop runs. Must stay.
- q3, `-> Self` at `Self = &Bag`: develop runs, r3k rejects. Must stay.
- q4, q1's `-> Self`: develop fails in C. Not a regression: fix or file S2, no extra build.
  Closed 2026-12-31: `Self` there is `T` at every slot (`plans/DECISIONS.tsv`, `REFERENCE_SLOTS.self-of-a-bare-impl`).
- q2, `v.nl()` / `T.nl(v)` in a generic at `T := &Bag`: develop E0601 / E0914. R3's class: green, or pinned with an issue.
- The stale `ctx.expected_type` after a throwing trial is its own bug: issue, S3.

**Q2. IN, latest READY Nov 13 08:00.** This amends VERDICTS-52's 18:00: R3 regressed twice against G2 after it was written (r3j, r3k). Three builds at most. Past either limit it is v0.2.78 without a consult, at no cost: piece 3 is v0.2.78 and the three issues are compile-time rejections. It merges alone.

**Q3.** (1) P3b gap 3 READY and merged: the seed need, now ahead of R3. (2) R3 narrowed. (3) Gap 1 stays v0.2.78, after R3 is merged or slipped; if slipped, R3 first.

**Q4. R3's Tier 1 adds:**

- Whole files: `impl_ref`, `for_macro_borrow`, `for_macro_borrow_strict`, `for_read_walk`, `ref_payload_binding`, `origins/reference_read_rule`.
- New `impl_ref` rows: `ArrayList(i32).new().clone().into_iter()` run and counted; q1; q3; q2 in both forms; q4 or its pin.
- `fixpoint_only.sh` and `gates_fast.sh` on the final head.
