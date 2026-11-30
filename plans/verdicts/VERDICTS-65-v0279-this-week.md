# VERDICTS-65 — v0.2.79 this week: cut it as the seed release on Wed–Thu with what is merged plus `Deref` Generation A, the leak fix, K4 and the `record-literal` retirement; the retype, batch 3b, the parser drop, L3 and test 7 are v0.2.80, which keeps v0.2.79's old dates (target Dec 11, latest Dec 19) and stays the claim release

**Binding, 2026-11-17 09:30 (times local, +08:00).** Read against `origin/develop` `c121df6cb` (#1982): VERDICTS-58
(plan) §1 and §4, VERDICTS-60…64, `VBD_RELEASE_SCHEDULE.md` §1 rows v0.2.79/v0.2.80 and §5f decision 37, §5g, §5h, §5i,
`VBD_V0279_RETIREMENTS_AND_CLAIM.md`, `ROADMAP.md`, `SEED_VERSION_AUTOMATION.md`, the coordinator log to 08:53,
`vbd-logs/retype/{STATE.md,v3-summary.txt,v3-diag.log,v79-summary.txt}`, `vbd-logs/retype3d/`, `test.yml`'s job list and
the published v0.2.76–v0.2.78 notes. Nothing was built, probed or edited; §8 lists what is inferred.

| | Verdict |
| --- | --- |
| Q1 | **No.** The full retype plus the parser drop cannot cut this week, and the parser drop is further away than the question assumes (F1). **Cut line: everything merged + `Deref` Generation A + the closure-capture leak fix + K4 + R8 (`record-literal` retires) + the red fixes.** 3c, 3d, 3e, batch 3b, the parser drop, L3, the fat cells and test 7 are v0.2.80. Release count stays 13 and the campaign's end date does not move. |
| Q2 | **Yes, in pieces, and it may straddle the tag.** Decision 37 forbids a hand-written lane across a sweep, not a tag between two identity-gated PRs. 3c rides only if it is green on the tip by Wed 08:00; otherwise it is the first merge after the tag. |
| Q3 | **Merge gates, local: G1, G3, G3b (3d/3e), the tool's own "pass 2 = 0, 0 files failing", tree-built fmt, and base = tip.** To CI: fixpoint, cli-diff, `tests/internal`, the ratchet. **G4 (ASan run of the retyped compiler) is not a merge gate but is a cut gate**: CI never runs the compiler under ASan. |
| Q4 | **Deferred, both.** Test 7 is defined on the candidate that carries the parser drop, so it runs once, on v0.2.80's. v0.2.79's notes make no claim. A re-probe of the audit corpus runs during the battery wait as a regression screen only. |
| Q5 | **Freeze Wed Nov 18 08:00. Cut target Thu Nov 19 (Wed midday if the first candidate battery is green). Last dispatch Sat Nov 21 12:00; Sunday is reserve for a release-run resume, not for merges.** |

## 0. Facts that decide it

- **F1. Batch 3b never landed, so the parser drop is gated on four things, not three.** `src/` on `c121df6cb` has 53
  top-level `ref(` declarations: the three trees and **50 records** (`ExecutionContext`, `ArgValues`, `YoError`,
  `Substitution`, `VcSort`, the seven `Codegen*Entry`/`ChunkRange` records, …). §5f decision 37 placed them in v0.2.78
  "as four to six short PRs"; the log's last word (Nov 13 12:59) is "remaining unstarted: v5b batch 3b", and only #1909
  (3a) is in `git log`. VERDICTS-58 decision 28's order for v0.2.79 does not list it. Beside it: 32 test files, 12 cli
  fixtures and one std file still spell `ref(`, and `is_reference_semantics`/`is_atomic_rc` has 163 sites.
- **F2. The retype's measured pace.** 3c (641 insertions, 65 files) has been in work since Nov 15 20:00, has been
  regenerated three times, and at 08:50 today stopped on one E0601 (`calls/function.yo:7982`, 18 files behind it). 3d's
  first rehearsal pass inserted **3,874** clones and listed 16 sites; 3e's step A is 515 constructions and 848 patterns
  in 161 files. One regenerate-and-gate cycle is 4–8 h.
- **F3. Every regeneration of 3c was caused by a hand-written `src/` PR landing under it** (#1975, the two flips). The
  lane has not yet had a quiet base.
- **F4. Everything v0.2.80 needs from the v0.2.79 *seed* is merged or hours away:** the `str` flip (#1980, for
  S3b-`str`), the `deref` flip (#1976, for the mode's retirement), `Deref` Generation A (for the two std impls). The
  retype and the parser drop are seed-neutral (VERDICTS-64 decision 2: B0 checks T1).
- **F5. Claim (L) already lives in v0.2.80's notes** (§5h decision 51), and v0.2.80 is already a forced release.
- **F6. CI covers the fixpoint, stage-3 identity, cli-diff, the `tests/internal` shards and the ratchet. It cannot run
  the compiler swap (no B0) and never runs the compiler itself under ASan** (its ASan legs run test programs).
- **F7. v0.2.78's published notes carry four promises about v0.2.79:** "`Deref` on `ArrayList`/`String` moves to
  v0.2.79"; "`Hash(&T)` and `ToString(&T)` … (v0.2.79)"; "the one-block cell moves to v0.2.79"; "**for one release**
  `Rc(&T)` and `Arc(NonSend)` type-check as types". `DYN_DESIGN.md` repeats the third on six lines, and
  `ERROR_DIAGNOSTICS.md` says `record-literal` "retires in v0.2.79".

## 1. Q1 — the cut line

1. **v0.2.79 does not wait for the retype or the parser drop.** *Why: F1 and F2. The serial path is 3c → 3d → 3e → 3b
   (4–6 PRs) → the drop (163 sites, the VERDICTS-42 backstop, ~45 test and fixture files); at the measured pace that is
   ten or more working days even on the fast path, and nothing in it is visible to a user before its last PR.*
2. **v0.2.79 is cut as the seed release.** Content: #1975–#1982 as merged, `Deref` Generation A (deref-owner), the
   closure-capture leak fix (S1), K4, R8, and the fixes for develop's reds. *Why: F4. Publishing the seed now gives
   S3b-`str` and the `Deref` std impls their compiler three weeks earlier than a Dec 11 cut would, at no claim cost
   (F5).*
3. **`Deref` Generation A is the only item the cut waits for, and only until Wed 20:00.** Past that the cut goes without
   it, the std impls move to v0.2.81 and the notes retract v0.2.78's sentence in full. *Why: it is the one unmerged
   Generation A with a Generation B behind it; a missed seed costs that item a release, a held cut costs every item.*
4. **Riders with one deadline, the Tue 22:00 slot: K4, R8, and the `Rc`/`Arc`/`ArcWeak` `where` bounds** (the parked
   Generation B of `SEED_VERSION_AUTOMATION.md`, due on the v0.2.78 seed: three declarations in the prelude). A rider
   that misses the slot merges after the tag. *Why: R8 and the bounds each keep a published sentence true (F7); none is
   worth a slot of its own.*
5. **Out of v0.2.79, into v0.2.80, in this order:** 3c (unless decision 11's door is open) → 3d → 3e, batch 3b in the
   gaps → the parser drop with the backstop deletion → S3b-`str` → the fat cells and L3 if READY, else v0.2.81. The
   `Deref` std impls and `--migrate deref`'s retirement are std/CLI PRs off the retype's surface and land as soon as
   the seed is v0.2.79. *Why: this is VERDICTS-58 decision 28's order with the tag moved in front of it.*
6. **v0.2.80 takes v0.2.79's old dates: freeze Dec 9, target Dec 11, latest Dec 19.** Decision 33 moves with them: past
   Dec 19 the parser drop opens v0.2.81 and v0.2.80 is cut with S3b-`str` (count 14, claim (L) one release later).
   *Why: the work is the same and starts about a week earlier than planned (the old plan began the retype's merges on
   Nov 26); the old v0.2.80, a cadence cut a week after Dec 11, folds into it, so the campaign ends no later.*
7. **Batch 3b gets an owner at the freeze** (the first Opus slot the freeze releases): `VcSort` first, on a branch off
   the frozen tip, no PR before the tag. Its PRs merge in the gaps between retype PRs and none stays open across one.
   *Why: F1; it is on the drop's critical path and is the only part of that path nobody holds.*
8. **What each option costs.**

   | Option | Cut | Claim (L) | Claim (S) | §5h retirements |
   | --- | --- | --- | --- | --- |
   | Hold for 3c+3d+3e+3b+drop | Dec 1–11 | "(L) except value `str`" at v0.2.79; (L) at v0.2.80 | test 7 on v0.2.79's candidate | unchanged |
   | **This verdict** | **Nov 18–21** | both halves pending at v0.2.79; **(L) at v0.2.80, as before** | **test 7 on v0.2.80's candidate; asserted beside (L)** | `record-literal` retires as planned; `deref` (v0.2.80) and `unsized` (v0.2.81) unchanged; `ref`/`atomic`'s last release becomes v0.2.79; count 13 |
   | Cut Sunday with all three retypes, no drop | Nov 22 | same as this verdict | same | same; three more days at risk for no user-visible or claim gain |
   | Cut today, without `Deref` Generation A | Nov 17–18 | same | same | the std impls slip to v0.2.81; v0.2.78's promise retracted in full |

   *Why the second row: the only thing given up is the sentence "(L) complete except the value spelling of `str`" in
   v0.2.79's notes, which no published text has asserted yet.*

## 2. Q2 — the retype in pieces

9. **Any prefix of {3c, 3d, 3e} is a releasable tree, and the sequence may straddle the tag.** *Why: each PR is atomic and
   gated by compiler-swap identity, so the tree after it is the same compiler; V5 part B has straddled releases since
   batch 3a rode v0.2.77. Decision 37 and #1813 are about hand-written evaluator work merging across a tree-wide
   rewrite. That hazard is merge traffic, and a version-bump commit is not traffic.*
10. **The rule that does bind: no hand-written `src/` PR merges between a retype's final regeneration and its merge,
    and a retype PR merges only when its gated tree's base is develop's tip.** *Why: F3. This replaces "regenerate when
    the base moved" (three times, 4–8 h each) with "generate once on a quiet tip".*
11. **3c has one door into v0.2.79: green (decision 13's gates) on the tip, merged last in the Wed 08:00 slot.** It
    folds that slot's PR branches before they merge (they are known by Tue 22:00). No slot is opened or held for it,
    and a green battery is never spent to add it. If it rides, G4 becomes a cut gate (decision 15), and a red traced to
    it that one fix batch does not clear is a revert. *Why: riding buys CI's verdict on 3c a day before 3d's real run
    and nothing else; 3d's critical path is its own rehearsal and prep, which stack on 3c's branch either way.*
12. **Otherwise the freeze is 3c's window.** It is regenerated once on the frozen tip, runs VERDICTS-64's whole list
    while the box waits on batteries, and is the first merge after the tag; the version bump is folded without a
    re-gate. 3d's prep PR follows it, then 3d. After the tag, B0 and B1 of one PR are built by the same seed.
    *Why: the freeze is the first quiet base the lane gets, and an idle box is when the long gates are free.*

## 3. Q3 — the retype's gates on the fast path

13. **Merge gates, local, for 3c, 3d and 3e:**
    - the tool's last pass over `src/` and over `tests/internal`: 0 insertions, 0 files failing, 0 listed; census 0;
    - **G1**: B1 `check ./src` and `./std`, B0 `check ./src` on the PR tree;
    - **G3**: the swap on `src/main.yo`, `cmp`;
    - **G3b** (the 150-program corpus swap, ~25 min): required for 3d and 3e, optional for 3c (150/150 twice already);
    - `yo fmt --check` with B1 on the changed files; decision 10's base rule.

    *Why: G3 and G3b need B0, which CI does not have. G3b matters more for `AstExpr` and `EvalValue` than for `Token`:
    async, effects and comptime-heavy paths are in the corpus and thin in the compiler's own source. The fmt check is
    two minutes against a battery lost (Nov 16 07:53).*
14. **To develop's battery: G2 (fixpoint), G7 (cli-diff), G9 (`tests/internal`), G6 and decision 10's allocation
    reading.** VERDICTS-64 decision 4 still holds there: a golden diff or a behaviour red from a retype PR is reverted,
    never re-recorded, and the ratchet is read against the PR's prediction before the next tree merges. *Why: F6;
    these are exactly what the fast path hands to CI.*
15. **G4 is a cut gate and a next-tree gate, not a merge gate.** The ASan build of the retyped stage 2 runs
    `check src/main.yo` with zero reports before any tag that contains the PR and before the next tree's retype
    merges. It starts on the first tree that passes G1+G3 and stays valid across folds that add no tool insertion.
    G5 is read off the same run's summary line (3c: 806 bytes in 28 allocations); the B0 comparison is run only if it
    exceeds 64 KB. G8 is a readout when the T0 emit exists. *Why: identity proves the output, not that the retyped
    binary is memory-safe while producing it; 3c turned 353 counted copies into borrows and moves, and nothing in CI
    looks. The run takes 3.5 h on the loaded box, so it must not sit in front of a merge, and must sit in front of a
    published binary.*

## 4. Q4 — test 7 and the second audit

16. **Neither runs for this cut; v0.2.79's notes make no claim.** Parts (c) and (d) of test 7 are defined "after the
    parser drop", so a run now would be repeated in full; ten probing agents do not fit under five Opus slots in a
    release week. *Why: decision 8 exists for this case, and with (L) already in v0.2.80 both claims are then asserted
    in one place, on one candidate.*
17. **Part (a) is the battery's origins job; part (b) runs once as a regression screen** (one Sonnet agent, one heavy
    slot, on the candidate binary, started at the freeze). An accepted-and-ASan-dirty program in clusters 1–8 that
    v0.2.78 rejected is fixed forward if one batch does it, else filed and listed by path; either way it is fixed in
    v0.2.80 (VERDICTS-58 decision 5: regressions do not carry two releases). It never holds the cut. *Why: two flips
    and S3b-`Dyn` changed what the checker reads; the corpus is the cheap way to learn that before users do.*

## 5. Q5 — the plan

18. **Merges happen in slots, and each slot's battery is read before the next.** Fast path until the freeze; after it
    a `fix(develop)` PR reproduces its red locally and shows it green on a tree-built binary before it merges. Docs
    PRs merge inside a slot, never while a candidate battery is in flight. *Why: every push supersedes the pending
    battery, and from the freeze on a battery (3 h) is the scarce resource, not agent time.*
19. **Agents: at most five Opus until the freeze, four from the freeze to the tag.** *Why: on Nov 15 all six agents hit
    the 5-hour spend limit at once; that stall cannot happen while a candidate's reds are being fixed.*

| When | Slot / event | Lanes (O = Opus, S = Sonnet) |
| --- | --- | --- |
| **Tue 14:00** | Slot 1: deref-owner, the leak fix, K4, whichever is green on check src/std + own tests. Battery A. | O: `derefowner`, `ccmove`, `retype` (fix the E0601; rehearse, do not chase the base), `retype3d` (rehearsal, 3d prep), `redfix` (`tests/dyn` S2, registry-examples leak). S: `cli` (K4 → R8 → the LSP golden), `bounds`, `docs`, `relnotes` |
| **Tue 22:00** | Slot 2, **last hand-written riders**: R8, bounds, the three red fixes, battery A's fixes, deref-owner if it missed. Battery B overnight. | `ccmove`'s and `derefowner`'s slots become `fixfwd` ×2 (codegen/CLI; evaluator). `retype` folds the slot's branches |
| **Wed 08:00** | **FREEZE.** Slot 3: battery B's fixes, the docs PR, 3c last if green (decision 11). Battery C is the first candidate battery. | O: `retype`, `retype3d`, `fixfwd` ×2. S: `expref` (five README repos on the candidate), `reprobe` (decision 17), `relnotes` pass 2. `v5b3b` starts when an Opus slot is free |
| Wed 11:00 | C green and the battery-head diff empty → **dispatch `release.yml`** (pre-authorized, any hour). Else one fix batch, merged by **Wed 20:00**; battery D. | deref-owner's last chance is this batch (decision 3) |
| **Thu Nov 19** | D green → dispatch (target). Else fix batch by 12:00, battery E, dispatch by 18:00. | after the tag: 3c (if it did not ride), 3d prep; `Deref` std impls; curate notes; pin the README repos |
| Fri Nov 20 | Second fallback loop: fix batch by 10:00, dispatch by 15:00. | |
| **Sat Nov 21 12:00** | **Deadline: green battery on the tip and the release dispatched.** | |
| Sun Nov 22 | Reserve: a `bump=none` resume (fix the draft's `target_commitish`), notes, pins. No merge the cut depends on. | |

20. **Fallback triggers.**
    - `tests/dyn` S2's root fix not READY by Tue 22:00: the row moves to a check-only cli case, the issue stays open and
      is listed.
    - R8 not merged by Tue 22:00: the docs PR changes "retires in v0.2.79" to v0.2.80 and the notes say so.
    - 3c not green on the tip at Wed 08:00: decision 12.
    - A red traced to 3c not cleared by one batch: revert it; the cut is on the revert's battery.
    - A flaky job (the macOS-intel runner): one rerun, as always.
    - No green battery by Sat 12:00: revert the PRs the reds trace to (never the two flips or S3b-`Dyn`, which v0.2.80
      builds on) and dispatch on that battery by Sat 20:00.
    - The Release run is never cancelled; an interrupted one is resumed with `bump=none`.

## 6. What the release notes say

21. **A status paragraph instead of a claim, first under `## Changes`:**

    > **Values-by-default is not complete in this release.** `ref(...)` and `atomic(...)` declarations still parse,
    > with the deprecation warning; they become error E0009 in v0.2.80, once the compiler's own last `ref` types are
    > converted. The value spelling of `str` remains as an alias of `&(str, static)` and is deleted in v0.2.80. The
    > soundness statement is not made here: its test runs on the v0.2.80 candidate, after the parser change. Both
    > statements are made in v0.2.80's notes.

    *Why: §3.3's two draft blocks both open with "(L) complete except the value spelling of `str`", which is false
    while `ref` parses. Saying what is pending and where is decision 8's form.*
22. **Breaking changes are named with their migration path:** `str` is unsized (the one break: a generic `x : &T` at
    `T : Type` taking a string, E0619, fixed by `T : ?Sized`); plain `dyn(v)` is E0620 (migrate on v0.2.78 with
    `--migrate unsized`); `yo skills install` is gone; `--migrate record-literal` is gone, so a v0.2.77 tree passes
    through v0.2.78; this is `--migrate deref`'s last release; a fetched dependency reads references with `.*`.
23. **`### Retracted claims` carries, as they turn out:** `Deref` on `ArrayList`/`String` (the compiler half is here,
    the two std impls are v0.2.80); the one-block `Rc`/`Arc(Dyn)` cell and the owned `downcast` on them (v0.2.80, not
    v0.2.79); `Hash(&T)`/`ToString(&T)` (v0.2.80 unless a std-only PR made slot 2); "for one release" for `Rc(&T)` as a
    type (kept if the bounds rider merged, else "one more release"). The S1 in #1981 (`FnOnce`/`FnMut` into
    `Dyn(Fn)`, present on v0.2.78) is stated as a fix of a shipped hole.
24. **If 3c rode:** one line under "Compiler performance and memory" with the swap identity, the ratchet's measured
    delta against the +0.4% prediction and G4's result. No user-visible change is claimed for it.
25. **Known issues are generated at the tag** (§3.5 of the ledger), plus whatever the re-probe screen filed.

## 7. Record keeping (the docs PR of slot 3, then one PR after the tag for PR numbers)

- Schedule: the header revision; the v0.2.79 row as built (seed release, cut date); the v0.2.80 row gains 3c–3e, batch
  3b, the parser drop, L3, the fat cells and test 7, with target Dec 11 and latest Dec 19; §5j (VERDICTS-63, still
  owed) and §5k (this verdict: decisions 1–7, 9–12, 15–17). §3's count stays 13.
- Ledger: R6 (3d, 3e, and 3c unless it rode), R7 and R12 move to v0.2.80; R7's "last release of the old form" is
  v0.2.79; §3.2–§3.3 are replaced by decision 21's paragraph; a v0.2.80 ledger opens when this one is archived.
- `ROADMAP.md`: the v0.2.77 row's "moved to v0.2.79" and the v0.2.79 and v0.2.80 rows.
- `DYN_DESIGN.md`, both languages: the six "v0.2.79" lines about the one-block cell and the owned `downcast`.
- `SEED_VERSION_AUTOMATION.md`: the bounds' Generation B marked done or re-dated.

## 8. Not verified here

- Nothing ran. The 50-record count is a `git grep` of `^Name :: ref(` on `c121df6cb`; whether each is a 3b record or a
  shape the parser PR was meant to convert itself is read from §5f decision 37, not from a branch.
- That the E0601 stopping 3c is one site and not a class (one error is all `v3-diag.log` shows).
- That the bounds rider is three lines: `src/` or the tests may hold a type the restored bounds reject.
- Whether `Hash(&T)`/`ToString(&T)` are unblocked on the v0.2.78 seed; no lane owns them.
- The battery and release durations (3 h, 3 h) are v0.2.78's; the "ten working days" for v0.2.80 is VERDICTS-58's
  estimate, unchanged by any new measurement except 3c's pace.
- That the K4 lane is far enough along to take R8 by Tue 22:00.
