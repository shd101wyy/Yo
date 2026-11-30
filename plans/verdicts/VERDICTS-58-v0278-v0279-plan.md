# VERDICTS-58 (plan) — v0.2.78 and v0.2.79: what "VBD complete" means, the lanes, the dates, and five re-decisions

**Binding, 2026-11-12, late (times local).** Read against `origin/develop` `ece5e5cfd` (#1920): the schedule's v0.2.77–v0.2.79
rows and §5f 30–38, the audit (§3 as on `origin/docs/v0277-coord-known-issues`, §8, §9), `BORROW_CHECKER_COMPLETENESS.md`
§6–§9 and §11, `ROADMAP.md`, decision 49's S2/S3 text, VERDICTS-49…58 and the Nov 12 handover. Nothing built or probed; §6
lists what is inferred. (This file is separate from `VERDICTS-58.md`, the (d)/capfix verdict.)

## 0. Three facts that shape everything below

- **F1. N2c–N2f and P4 are unscheduled.** `REFERENCES_AND_ORIGINS.md` still says "N2c–N2f and G2 (v0.2.77)" and the v0.2.77
  row lists P4 with N2d/N2e, but none landed (audit §8: the container/cell wall E0909 stands) and neither the v0.2.78 nor the
  v0.2.79 row names them. P5 (`Rc(&T)`) depends on N2d, so it is homeless too.
- **F2. Two parity items need two seeds.** P6 and P7 are "Gen A compiler, Gen B std". P7's Gen A is placed in v0.2.78; P6's
  is not placed at all, so P6 as scheduled (v0.2.79) cannot finish before v0.2.80.
- **F3. S3 is already two releases.** VERDICTS-55 item 2 and decision 49's text: S3's `str`/`slice_copy` deletions ship one
  release after S2's `str` rewrites publish. With S2 in v0.2.78 that half is v0.2.79; the v0.2.78 row's "VBD's language work
  completes with S3" is true only of the `Dyn` half.

## 1. Q1 — the criterion for "VBD complete"

1. **The claim is two statements, and only these two.** (L) The language migration is complete: every declared type is a
   value, `ref`/`atomic` are E0009, `?Sized`/`Dyn`/`[T]`/`str` are the unsized types with no legacy spelling, every
   `--migrate` mode is retired or in its last release. (S) The checker is sound on what it accepts: no known program in safe
   code that `yo check` accepts and that is memory-unsafe through ownership, moves, drops, references, origins or captures.
   *Why: these are what VBD changed; a claim wider than the change cannot be tested, and one narrower would hide §3.*
2. **"Rust-parity expressiveness" is a separate claim, not made at v0.2.79.** It is made when G-C's `DIVERGENCES.tsv` has no
   row of kind "rejected pending a parity item". *Why: a wall is a limitation a user sees as an error; a hole is a
   use-after-free. Only the second falsifies "complete".*
3. **The blocking test for a finding:** it blocks (S) iff it is accepted-and-unsafe (§3.1), its cause is in VBD's own
   machinery (clusters 1–8, plus A40 and A43), and it is neither fixed nor walled. **A wall closes it**: a rejection with a
   code at exactly the positions the rule does not cover yet, with the positive twin recorded as a limitation. *Why:
   decision 33 and VERDICTS-57/58 already use this; it keeps the date and the claim both honest.*
4. **Must close (fix or wall) before the claim: clusters 1, 2, 3, 4, 5, 6, 7, 8 in full, and from cluster 9 A40 (a global
   holding a reference to a dead local: an origin rule) and A43 (`MaybeUninit`'s public field: a one-line std fix).** Also the
   `ref`-era residual of audit §8 (`f(&h.xs, h2)`), which closes with the parser PR. *Why: each is a UAF/double free/
   miscompile in safe code through the machinery the claim names.*
5. **May be listed as post-VBD known issues, each by document path in the notes:** A41, A42 (the D1 thread reach walk) and
   A44 (decision 18 rule 3, S2); B1–B3, B5–B7 (loud compiler failures: a crash or invalid C, never a wrong binary); C1–C13
   (wrong rejections and diagnostics); every wall (N2c–N2f, P4, P5, P6, P7, P10, P11, P15 and any cluster position closed by
   a wall). **B4 and B8 are new since v0.2.76 and are fixed in v0.2.78** (not claim gates, but regressions do not carry over
   two releases). *Why: A41/A42 belong to `PARALLELISM_RULES.md`, which VBD did not change; the rest fail loudly.*
6. **A41/A42 force one edit now:** `ROADMAP.md`'s "Parallelism soundness … Done" gets a dated known-gap clause naming both
   issues, in the post-cut docs PR. *Why: listing them outside the VBD claim is only honest if the claim they do falsify is
   corrected where it is made.*
7. **(S) is asserted by a test, not by an empty table.** On the v0.2.79 release candidate: (a) G-A, G-B, G-E green; (b) the
   audit's probe corpus re-run in full (the ~1,600 programs plus pass 2) with zero accepted-and-ASan-dirty in clusters 1–8;
   (c) G-D, with the audit's axes of §6 in its grammar, one clean nightly on the candidate; (d) a second independent
   adversarial pass (ten probing agents, one day) after the parser drop, zero new S1 in clusters 1–8 or each one walled. The
   notes state the counts. *Why: the first audit found 52 S1 with three gates green; only a falsification attempt on the
   candidate makes the sentence defensible.*
8. **The release and the claim are decoupled.** v0.2.79 is cut on its schedule; if test 7 has not passed, its notes say
   "language migration complete (L); (S) pending, see known issues" and the claim is made in v0.2.80's notes. *Why: the
   maintainer's two wishes (no slip, a correct claim) conflict only if one cut must carry both.*

## 2. Q4 first — what is re-decided now (the lane plan depends on it)

9. **N2c–N2f, P4 and P5 leave the campaign: post-VBD lane A, first item (v0.2.80–v0.2.81).** *Why: F1; the audit's
   recommendation (no new accepted surface before the clusters close; each multiplies their positions); and v0.2.79's
   evaluator must be quiet for the three-tree retype (decision 37's #1813 precedent). They are walls, listed under
   decision 5.*
10. **P6 (scoped threads) leaves the campaign, behind A41/A42.** *Why: F2 (it needs a Gen A in v0.2.78 that nobody
    scheduled), and it widens thread surface over a reach walk known to be unsound.*
11. **P7 is not a gate and gets no release of its own.** Its Gen A lands in v0.2.78 only if a lane is idle after Nov 20; if
    it misses that cut, both halves are post-VBD. *Why: F2; pure expressiveness; it adds no loan shape but costs an
    evaluator lane in the busiest window.*
12. **P1 moves behind cluster 4, in the same lane** (decision 20 below). **P2 merges only with negative G-B rows for a
    holder over an inner local at a block tail and an arm tail** (A12/A22's positions); if it misses Nov 13 12:00 it is the
    first merge of v0.2.78. *Why: `BORROW_CHECKER_COMPLETENESS.md` §7's own reverse check calls P1 and P2 unsafe without the
    join, and A18/A19a/A19b show the join is partly built.*
13. **S3 is split in the schedule text: S3a (the `Dyn` legacy deletions) v0.2.78 after S2's flip; S3b (`str`/`slice_copy`)
    first PR of v0.2.79.** "VBD's language work completes" moves to v0.2.79's row. *Why: F3; the row currently promises
    something a verdict already withdrew.*
14. **Brace groups Generation B stays second in v0.2.78, back to back with `deref` Generation B as ONE sweep window.** *Why:
    two tree-wide sweeps in one window cost every lane one merge instead of two; moving it to v0.2.79 would put a sweep in
    front of the retype and add a retirement release.*
15. **G-D (the generator) moves from v0.2.79 to NOW, and G-C follows it in the same lane.** *Why: it is the gate that finds
    shapes nobody thought of; found in the last week it guarantees a slip, found now it feeds the cluster lanes. It needs no
    build of its own and touches no `src/` file.*
16. **A cluster-3 backstop is added to G-E: "empty is not a default".** An origin-carrying value whose computed origin is
    empty, and whose emptiness is not justified by a rule (a module-level lend, a literal, a `static`-typed slot), is E0923
    at the sink. *Why: A12, A14, A21, A22 compute an origin and get ∅, so the totality count of 0 does not see them; this is
    the generic wall for decision 3 and the reason clusters 3 and 7 cannot slip silently.* (Inferred from the audit's text;
    the `arms` lane confirms it against A12 before building it, §6.)
17. **Every v0.2.78 Generation B is rehearsed against the v0.2.77 release-candidate binary before the cut** (decision 22).
    A rehearsal failure that one compiler rider fixes holds the cut up to one day. *Why: a capability missing from the seed
    costs a whole release (~10 days); a rider costs one battery.*

## 3. Q2 — v0.2.78

**The three lanes being started now**

18. **Cluster 8, evaluator half (A36, A37, A38, A39): good, start.** Three PRs: A36+A37 (moves in a guard and a `while`
    condition), A38+A39 (`x = x`, a literal on the left of `=`), then **A26, moved here** from the codegen half. *Why: A26's
    own root-cause section is `property_access.yo` and `place_root_binding` in `utils.yo` (a `&mut` field read is a copy of
    a move-only value), not emission.*
19. **Cluster 8, codegen half: start with A16, A45, A53+A54 only.** A46 moves to the `modes` lane (decision 23). A53 and
    A54 are one PR on #1898's `_collect_operand_holds_list`; A45 changes drop placement, so it carries the dup/drop
    emit-diff and the three `tests/internal` drop files. *Why: A46's cause is `assignment.yo` and `utils/closure.yo` (an
    `Fn` body may write a by-value capture), the same rule as A47 in cluster 2; a codegen lane editing those files collides
    with two evaluator lanes.*
20. **P1 as a standalone lane: a bad idea. Re-scope it as the `flow` lane: cluster 4, then P1.** Order: G-B rows first
    (A18, A19a, A19b and P1's negatives: a re-point to an inner-scoped local in a loop body and in an arm), all failing
    today; the reaching-definitions join including the back edge; A11, A25, A27 (a store through a local or returned `&mut`
    grows the flow set); P1's widening last, as a PR of its own. *Why: P1's design sentence is "`r`'s loan set becomes the
    join over reaching definitions"; shipping the widening before that join is A19a with a new spelling.*

**Lanes (≤12 agents; about 6 heavy slots are effective, so starts are staged)**

| Lane | Content, in order | Owns (conflict surface) | Starts |
| --- | --- | --- | --- |
| `sweep` (spine) | `deref` Gen B → brace Gen B → … → S2's `unsized` sweep → kebab Part C (last) | whole tree, in windows | rehearsal now; real after the seed |
| `d49` | S2 flip (with L2) → S3a | `std/prelude.yo`, the `dyn` arms | **draft now** on a tree binary as seed |
| `g2` | P3b gap 1 (operator operands) → G2 piece 3 → G3 | operator dispatch; std collections | gap 1 now; the rest after the seed |
| `v5b` | batch 3b, 4–6 PRs, `VcSort` first | record declarations in evaluator/codegen | after sweep window 1 |
| `c8e` | decision 18 | move tracking, `assignment.yo`, `property_access.yo` | **now** |
| `c8c` | decision 19; then B4, B8 | `src/codegen/exprs/` | **now** |
| `flow` | decision 20 | `bind`/join in `utils.yo`, `begin.yo`, loops | **now** |
| `gates` | G-D with the audit's axes → G-C | `scripts/`, `tests/origins/` only | **now** |
| `calls` | cluster 1 (A2) → A24, A4's generic-container form → cluster 3's call half (A5, A10, A14, A17, A56, A23's rest) | **`calls/function.yo`**, sole owner | rows now; code after the cut |
| `modes` | cluster 2 (A13, A20, A32, A33, A34, A47, A46, A6's bodyless half) → cluster 7 (A35, A50, A51, A52) | capture files, `consume`, the mutation mask | rows now; code after the cut |
| `arms` | decision 16's check → cluster 3's value half (A12, A21, A22, A3, A15) | `match.yo`, `begin.yo` value positions | after the cut |
| `sig` | A29, A48 (declaration side) → A40, A43, P12 → C13, C2, C3, C6, C11 | type compatibility, module-level bindings, std | after the cut |

21. **File ownership is exclusive: `calls/function.yo` belongs to `calls`; `utils.yo` is shared by region (`bind`/join:
    `flow`; `access`/captures: `modes`; `origin_of` value positions: `arms`).** Another lane needing a hunk there hands it to
    the owner. *Why: VERDICTS-58 §1's reasoning (two lanes in `lend_through` conflict) generalized; #1904×#1908 turned
    develop red on exactly this.*
22. **Start now, before the cut (branches pushed, no PR opened, merged after the cut):** `c8e`, `c8c`, `flow`, `gates`, P3b
    gap 1, the S2 draft, and the G-B rows of `calls` and `modes` (new files, conflict-free). **Rehearsals during the freeze
    (one build each, on the frozen tip as seed):** `deref` Gen B with the local deletion binary; brace Gen B sweep and flip;
    G3's deletion; G2 piece 3's four impls; S2's sweep and a stage-1 of the flip draft. *Why: all are seed-independent to
    write, and the rehearsals are decision 17.*
23. **New code is written in the post-sweep spellings from today:** `.{ … }` records and no `r.*` on a read-through
    referent. *Why: #1888 and #1835 are on develop, so both spellings check now and the sweeps then leave new hunks alone.*
24. **Order of merges.**
    1. **M0 (cut → sweep window 1, about a day):** P2 if it slipped, `c8e`, `c8c`, B8, whatever of `flow` is READY.
    2. **W1 (Nov 15–16):** `deref` Gen B, then brace Gen B. No hand-written `src/` PR merges inside the window; every
       lane merges develop once, after it.
    3. **Main window (Nov 16–21), two merge slots a day (08:00, 20:00), one battery per slot:** G2 piece 3; batch 3b one PR
       per slot at most; clusters in §9's order where they share files: 1 before 5's `lend_through` half before 3's call
       half (all `calls`); 2 before 7 (`modes`); 4 before P1 (`flow`); `arms` and `sig` any slot.
    4. **W2 (Nov 21–22):** S2's sweep (seed-safe, first), the flip with L2, S3a, G3.
    5. **W3:** kebab Part C, alone, last. Freeze.
    *Why: sweeps are regenerated and never hand-merged (decision 37), so hand-written lanes pay one merge per window; the
    two-slot rhythm is VERDICTS-52's and held for v0.2.77.*
25. **Every cluster has a wall date: Nov 20 18:00.** A cluster whose rule is not in final gates by then lands its wall
    instead (one PR, one day), and the rule continues behind it. *Why: decision 3; it is the only way all eight clusters
    are closed at the v0.2.78 cut without holding it.*
26. **Tier 1 for every cluster PR** is §9's list of `BORROW_CHECKER_COMPLETENESS.md` plus the handover's merged-tree check
    when the branch does not contain the tip. Each PR lands its G-B rows first, failing. *Why: unchanged discipline; #1913
    is what skipping the merged-tree check costs.*
27. **Parity in v0.2.78 is P1 (decision 20), P2, P3b gap 1, P12 and G-C; P5 and P7 per decisions 9 and 11.** *Why: these
    are the items that either unblock a Generation B or add no position to an open cluster.*

## 4. Q3 — v0.2.79, and the dates

28. **v0.2.79's evaluator is reserved for the retype.** Order: S3b (day 1, beside 3c) → 3c `Token` → 3d `AstExpr` → 3e
    `EvalValue` → the parser drop (with the `ref`-era backstop deletion, VERDICTS-42) → the four mode retirements → L3 →
    K7/K4. Cluster work in this release is limited to walls being replaced by rules in files the retype is not in that day,
    and to fixes for what G-D and the re-probe find, merged between the retype's PRs. *Why: decision 37; a parallel
    evaluator lane across a tree retype is how #1813 produced an S1.*
29. **3c is rehearsed in v0.2.78's last three days** (the local `rc-clone` tool binary built, the emit-diff measured) so it
    merges on day 2 of v0.2.79. *Why: the retype is the critical path ("about two weeks of one lane"); the rehearsal is the
    only part of it that can be moved earlier without violating "written on the post-S2, post-rename tip".*
30. **Lanes in v0.2.79:** `retype` (spine), `d49` (S3b, L3), `gates` (G-D nightly, G-C divergences, the full re-probe),
    `fixfwd` ×2 (findings, by file owner), `docs` (retirements' table, the audit's §5 patches, K7/K4, the claim text), and
    the ten-agent second audit for one day on the candidate (decision 7d). *Why: fewer lanes than slots on purpose; the
    release is serial by nature.*
31. **Dates.**

    | | Freeze | Cut (target) | Latest |
    | --- | --- | --- | --- |
    | v0.2.77 | Nov 13 midday – Nov 14 08:00 | **Nov 14** | Nov 15 (+1 only for a decision-17 rider) |
    | v0.2.78 | Nov 23 20:00 | **Nov 25** | Nov 27 |
    | v0.2.79 | Dec 9 | **Dec 11** | Dec 19 (decision 37's existing backstop) |

    *Why: v0.2.77 took six days with one sweep-free spine; v0.2.78 has three sweep windows, S2 (the schedule's own
    "medium–high") and eight clusters, so the handover's Nov 19–21 is not credible. v0.2.79 cannot beat the retype: three
    serial tree PRs plus the parser drop is ten working days from Nov 26, then two days for test 7. Nov 26 – Dec 1 was
    never reachable.*
32. **v0.2.78's cut rules.** S2's flip not READY by Nov 21 18:00: cut with the sweep only, the flip and S3a open v0.2.79
    ahead of 3c, S3b and the `unsized` retirement move to v0.2.80 (count 13; the schedule's existing fallback). Kebab Part C
    still lands last in v0.2.78 if the flip has not started merging. A cluster is never a reason to hold this cut
    (decision 25). *Why: the forced content of v0.2.78 is what v0.2.79's retirements need published; nothing else.*
33. **v0.2.79's cut rule.** Past Dec 19 the parser drop opens v0.2.80 (unchanged). Test 7 failing does not hold the cut
    (decision 8). *Why: decision 37, kept.*

## 5. Record keeping (one plans PR after the v0.2.77 cut, with the audit's §5 patches)

- Schedule: the v0.2.78 row (S3a only; P5 out; P7 conditional; clusters and wall date; G-D/G-C; "language work completes"
  removed), the v0.2.79 row (S3b first; P6 and P7's std half out; test 7; decision 8), a new §5g with decisions 9–17 here.
- `REFERENCES_AND_ORIGINS.md` line 3 and its §6 row for P4: N2c–N2f, P4, P5 are post-VBD. `POST_VBD_PLAN.md` lane A: N2c–N2f
  + P4 + P5 first, then A41/A42, then P6, then P7.
- `BORROW_CHECKER_COMPLETENESS.md` §6 (G-E's third check), §9's table (P1 behind cluster 4; P5/P6/P7 moved; G-D now).
- `ROADMAP.md`: decision 6's clause; the v0.2.77–v0.2.79 table trued; the positioning sentence keeps "Rust-parity" as a
  target, not a v0.2.79 fact.

## 6. Not verified here

- Nothing ran. The lane-to-file map is from the issues' root-cause sections for A16, A26, A46, A53 only; the other
  assignments follow §9's cluster descriptions and may need one hand-off each.
- Decision 16: that A12/A14/A21/A22 reach their sink with a computed-empty origin (and not `.None`), and that a "justified
  ∅" can be told from a defaulted one where the set is built. If it cannot, the wall for cluster 3 is per position, as
  decision 33's interim wall was.
- That A53 is still open after #1898 (the issue says #1898's list skips lends on purpose, so I expect yes).
- That the v0.2.77 candidate, as seed, stage-1-compiles S2's flip, G3 and G2 piece 3. Decision 17 exists because this is
  the kind of premise that failed for `deref` (decision 36) and for the blanket impls (VERDICTS-49).
- The retype's "two weeks of one lane" is the schedule's estimate; decision 29's rehearsal is the first measurement.
- Heavy-slot capacity under twelve lanes (VERDICTS-52 measured six effective); the staged starts assume it.
