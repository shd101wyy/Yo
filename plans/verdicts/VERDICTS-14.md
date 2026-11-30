# VERDICTS-14 — decision 43 step 4 (N3) placement, 2026-11-03

Consultation #14, on n1d's `vbd-logs/d43-n3/PLAN.md` (§3 Q1–Q4) and the release count. Consistent with VERDICTS-13 (Q3, §6b, §8, §11, §14, B8-Q5/Q6) and schedule §5e decisions 24 and 26. Binding.

## Q1 — accept the re-placement: ACCEPT, with three amendments (0.85)

**Verdict.** N3 in v0.2.75 is its compiler halves; every std/src half moves to v0.2.76. The raw-pointer `*C` interim for `iter`/`slice`/`entry` is REJECTED, for B8-Q6's reason: a third interim shape inside one release is waste, and it would ship the very `IterPtr` shape N3 exists to retire.

**Reason.** Stage 1 compiles std with the seed, and the v0.2.74 seed (cut tonight) carries none of N1e-1, N1e-2, N1f or the S2 fix. Every holder reads a reference field (N1e-2) through a method on an origin-parameterized composite (the S2); `impl(&C, IntoIterator)`, the `FnMut` slots and the blanket `&T` impls need N1f. None of that can be spelled in std before a seed carries it.

**Amendments.**
1. **Hard v0.2.75 gates, seed-relevant, in this order:** N1e-1 (already v0.2.75's first PR; the `deref` mode MUST ship in the last-migrations release), the S2 fix (`impl(generic(p : Origin), V(p), …)` methods found; small, first), N1e-2, N1f. A std half whose gate misses v0.2.75 cannot be written in v0.2.76.
2. **`Future(T, p)` is NOT seed-relevant** (std spells `Impl(Future(T, E))` elided, unchanged) and is a soft v0.2.75 item: it may slip to v0.2.76 at no count cost. It therefore leaves the critical path: the S2 fix → N1e-2 → N1f chain comes first.
3. **The retirement does not wait for N3's std halves** (§count below).

**Schedule.** v0.2.75: N1e-1, S2 fix, N1e-2, N1f (hard); `Future(T, p)` and the N3-2 Gen A shapes in `tests/` (soft). v0.2.76, in order: `deref` adoption over std/src with the exemption deleted (first), the std halves (`iter`/`slice`/`entry`, guards, `Rc.get_mut`, the JsonValue borrowed accessors, `impl(&C, IntoIterator)` ×7, the ~35 `FnMut` slots with Q10's rejection switched on, the blanket impls, the 11 codegen `walk_*` loops), then V5 Gen B, Part C, K7/K4, the retirement PR last.

## Q2 — `BorrowedWalk` versus the seed's desugar: option B (0.85)

**Verdict.** v0.2.76 retargets the tree desugar to `(&c).into_iter()` and std gains the impls; `BorrowedWalk` and its 12 std impls stay as the seed-compat protocol only (undocumented, E0610's note rewritten to name `impl(&C, IntoIterator)`, no user impls), and are deleted in v0.2.77 together with the `__yo_borrow_check` readers it alone needs. That deletion is recorded in schedule §7 ("out of the campaign"): it carries no `--migrate` mode and no README gate, so it adds no release.

**Reason.** The v0.2.75 seed's parse-time desugar emits `walk_*` for src's 98 borrowed loops; std must satisfy it for as long as that seed builds src. That is a seed gate, which the no-scaffolding rule permits (same class as `handle-ctors` retiring one release after it ships). Option A puts a raw-pointer cursor under the one loop form every program uses and rests the freeze on `__borrow_guard` alone for a release; C has no shape. One consequence to state in the v0.2.76 row: a user type whose only borrowed-`for` support is a `BorrowedWalk` impl breaks at v0.2.76's retarget. It is a hand rewrite guided by E0610, not a mode. The README-project migration on v0.2.75 greps the six projects for `BorrowedWalk` and records the count.

## Q3 — `Future(T, p)` scope: futures only (0.85)

**Verdict.** Futures only. The capture-struct half of `g_capture_borrows` stays behind `type_carries_origin` until N2d/N2e, per VERDICTS-13 Q3 and its totality condition: after the future half is deleted, the predicate's registry walk must still be total over the remaining wrapper kind, with `rc-of-ref-holder` the canary. The four `async-*` corpus rows re-record to E0911/E0912/ACCEPT as the plan lists; the A2 block's texts may move, with an empty emit-diff over the async tests.

## Q4 — owners: n1d takes the S2 fix then N1e-2; N1f is a parallel slot (0.8)

**Verdict.** n1d: N3-0 (S2 fix) → N1e-2 (N1e-1's direct continuation) → `Future(T, p)` → the N3-2 shapes. N1f opens as a separate slot now, `FnMut` half first (it needs nothing from N1e-2), the `impl(&T, …)` half (coherence key, `type_key` arm, probe order) rebased after N1e-2 merges. Both are flip-independent Gen A with empty emit-diffs; their gates are the corpus rows plus `tests/internal/type_key`.

## The release count: 9 holds; the retirement stays v0.2.76

**The retirement's real dependencies are three**, and none is an N3 std half: (i) v0.2.75 published with every mode, which is N1e-1 in v0.2.75; (ii) the six README projects migrated on v0.2.75 (every mode run, `.yo-version` pinned, `ref`-free); (iii) the in-tree `--migrate deref` adoption over std/src merged before the retirement PR deletes the mode, on the v0.2.75 seed that reads `.*`. Condition (iii) is exactly what §5e decision 26 already placed as v0.2.76's first PR. The 6× census (1,194 + 4,983 sites) is scale, not a gate: the mode regenerates on the tip, and V5 part B's `src/` sweep is in v0.2.75, so the two no longer collide — they are sequential.

**N3's std halves need no mode and no new seed boundary that the retirement needs.** N1e-2 "only rejects" (VERDICTS-13 §11: N1e-1 already rejects every spelling whose meaning changes, so N1e-2 adds no migration). The `FnMut` rejection (Q10 A) switches on with std's slots in v0.2.76 and is a per-diagnostic repair, not a mode. `impl(&C, IntoIterator)`, the guards, `Rc.get_mut` and the borrowed accessors are std additions.

**So: minimal plan that keeps the count.**
- v0.2.75 hard: N1e-1, S2 fix, N1e-2, N1f (plus the already-placed N2c–N2g, N1c-2, cells Gen B, B2b, W6b, part B).
- v0.2.76: `deref` adoption first; the std halves; V5 Gen B; Part C; K7/K4; retirement last.
- A std half whose gate missed v0.2.75 does NOT hold the retirement: it moves to §7 as post-campaign feature work, shipped without any mode or shim.

**What does force +1 (v0.2.77):** N1e-1 missing v0.2.75 (the mode would then first ship in v0.2.76, and the retirement moves to v0.2.77); a `deref` migration bug found on a README project (§3's standing risk); or v0.2.76's window not closing the `deref` adoption. The first is the one to defend: N1e-1 merges before anything else in the v0.2.75 window.

**Amendments:** schedule v0.2.75 row (the N3 line becomes "compiler halves + `Future(T, p)` soft; N1e-2, N1f, S2 fix hard"), v0.2.76 row (std halves after the `deref` adoption; the `BorrowedWalk` break), §7 (`BorrowedWalk` deletion, v0.2.77), §3 (the +1 triggers above); `REFERENCES_AND_ORIGINS.md` §8's N3 row gains the split; the S2 issue carries "v0.2.75, hard gate".
