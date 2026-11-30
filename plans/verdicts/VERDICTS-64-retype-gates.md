# VERDICTS-64 — the retype's gates: byte-identical C is replaced by compiler-swap identity (same tree, two compilers, `cmp`), an ASan run and a same-input leak comparison; the 17 hand sites stay hand sites and land ahead of each retype as a prep PR; decision 33's markers stay retired

**Binding, 2026-11-16.** Read against `origin/develop` `d7613d430`, `vbd-logs/retype/{PLAN-3c.md,STATE.md,status}`, the
rehearsal's emitted C (`vbd-logs/retype/emit/pf-base/yo.c`, `pf-swept/yo.c`) and `ab-*.txt`, the PR draft
`v0273/pr/retype-3c.DRAFT.md`, VERDICTS-39 §3–§4, VERDICTS-58 (plan) decisions 28–31, the plan's as-built record of
`--migrate rc-clone` and #1842's deleted marker code (`vbd-logs/retype/tool/1842-src.diff`), and the branches
`vbd/retype-3c` (tool) and `vbd/retype-3c-sweep-postflip` (`1a3fa3cff`). Probes are in `v0273/fable/probe-64/` (scripts,
sources, `results.txt`). Binaries: **B0** = `vbd-logs/retype/bin/yo-base2` (stage 1 of develop `96c5b029e`); **B1** =
`bin/yo-s1-swept` (stage 1 of the swept tree); **seed** = installed `yo` 0.2.77. **T0** = the tree at `96c5b029e`, **T1** =
the swept tree (`Yo-wt/retype-3c-sweep2`, `src/` at `1a3fa3cff`). Nothing in any repository was edited; the two heavy
probes took weight-1 heavy-lock tickets and only read `retype-3c-sweep2`.

| | Verdict |
| --- | --- |
| Q1 | **Byte-identical C between two trees is withdrawn; the gate is byte-identical C between two compilers.** B0 and B1 compile the same tree (T1) and the outputs are compared with `cmp`. It is reachable by construction and it holds for 3c (measured here, §0). Beside it: the fixpoint (kept), an ASan run of the retyped compiler with zero reports, a leak comparison on one input (no growth), the swap RSS (within 2%) and a no-re-record `cli-diff-test`. The static `__yo_incr_rc`/`__yo_decr_rc` counts are a readout with one tripwire, not a gate. The −663/−168 asymmetry is explained in kind here (§0, decision 6) and needs nothing more before merge. The same list gates 3d and 3e. |
| Q2 | **Keep hand-fixing. Decision 33's markers do not come back into the tool.** The shape is small in 3d/3e too (census: 15 `AstExpr` and 3 `EvalValue` sites by the method that finds 13 of 3c's 15, §0), the hand spelling is the better code, and it is valid before the retype, so the hand sites leave the retype PR: they land first as a small prep PR per tree. The tool gets one change: it lists what it skips. A tripwire (60 sites of the shape in one tree) reopens the question on a count. |

## 0. Measurements (ran here unless marked R = the rehearsal's)

| What | Result |
| --- | --- |
| R: same compiler, two trees, `src/main.yo` (B0 on T0 vs B0 on T1) | 141,546,427 → 141,510,372 bytes, 10,080 distinct normalized lines differ. Not identical, by construction (decision 1). |
| **Compiler swap, `src/main.yo`**: B0 on T1 (the rehearsal's `emit/pf-swept/yo.c`) vs B1 on T1 (`probe-64/swap-emit.sh`, same directory, same flags) | **Byte-identical: 141,510,372 bytes, sha256 `773c452dd2deffe8…` on both.** (The rehearsal's file lacks the final newline its own log has; B1's stdout is that file plus `\n`.) Stderr is identical too: 54 warnings, 21,925 bytes. B1's run: 52 min wall on the loaded box, peak 5.0 GB. |
| **Compiler swap, `tests/codegen-bootstrap`** (`probe-64/swap-corpus2.sh`: the 150 programs with a `main`), C, stderr and rc | **150 of 150 identical** (23.6 MB of C; 84 KB to 640 KB a file). |
| Compiler swap, ten language test files (`probe-64/swap-corpus.sh`) | 10 of 10 identical, C and stderr. Weak as a codegen corpus: `compile` of a `*.test.yo` emits little beyond the runtime (two files are byte-for-byte the same 88,499 bytes); what it compares is the evaluator's warnings. Not in the gate list. |
| Layout of the handle (both C files) | Identical. `Token` (`ref`) is `__yo_ref_header_t` + the eight fields; `__yo_cell(TokenData)` is `__yo_ref_header_t` + `TokenData` (the same eight fields). `Option` of either is a nullable pointer. `Rc.new` with `alloc : .None` reaches the same `__yo_rc_alloc(size)`. A `ref(enum)` constructor allocates `sizeof` the whole enum for every variant (`__yo_new_…_Atom`), so 3d/3e have no variant-sized allocation to lose. |
| **Swap RSS**, `check src/main.yo` on T1: B0 (`probe-64/swap-rss.sh`) vs B1 (R: `ab-swept-{1,2}.txt`) | B0 on T1: **1,920,284 KB**. B1 on T1: 1,923,784 / 1,924,020 KB. B0 on T0 (R): 1,902,216 / 1,903,040 KB. So the rehearsal's +1.1% is **+0.9% from the tree** (what the checker does with the new source) **and +0.19% from the binary**. |
| `__yo_incr_rc` occurrences (`probe-64/rc_sites.py`, by line shape) | 8,134 → 7,471 (−663): 805 inline dup sites on a token gone, 142 new (`T tmp = incr(tmp)`, the `Rc` spelling of the same dup). |
| Call sites of the handle's one-line `clone` body | T0: `Token.clone` (`yo_id_12235678642239554313000000`) 175. T1: `Rc(TokenData).clone` (`__yo_fs_271693494487327117`) 485. **+310.** |
| The tool's 600 insertions by kind (`git diff 96c5b029e..1a3fa3cff -- src`) | `Rc.clone(` +451/−129 = 322; `.clone()` +63/−28 = 35; `get_cloned(` +244/−1 = 243. 322 + 35 + 243 = 600. |
| `__yo_decr_rc` occurrences | 224,631 → 224,463 (−168): 1,092 NULL-checked sites gone (`if (x != NULL) { decr }`, the `ref` drop), 924 unchecked sites new (the `Rc` drop). |
| `live_census_t.py` on today's C | Its dispose hook matches nothing (`header.dispose_fn` occurs 0 times; disposal is `type_id` dispatch). The `gross` column still works; `live` is a ceiling. Not usable as a gate as it stands. |
| The hand-site spellings before the retype (`probe-64/src/prep_on_ref.yo`, `Tok :: ref(struct(...))`, B0) | Check clean: the hoisted key with `{ k }`, and `{ tok : &tok.* }` into `RefCell.with`. |
| After the retype (`Tok :: Rc(TokD)`, B0): `rc_a` unhoisted | E0901 ("the closure captures `tok` … cannot be moved: it is borrowed"). |
| `rc_b` hoisted key; `rc_c` `{ tok : Rc.clone(tok) }(s) => s.insert(key_of(&tok))` | Both check. |
| `rc_d` `{ tok : Rc.clone(tok) }(s) => s.insert(key_of(tok))` | E0914: the mechanical spelling needs the marker. |
| Census of the shape (`probe-64/closure_census.py`, text level, fn parameters typed `&T` only) | `Token`: 8 `with_mut` + 5 `with` (the rehearsal's real 10 + 5: it misses two locals). `AstExpr`: 15 `with_mut`, 0 `with`. `EvalValue`: 3 `with_mut`, 0 `with`. |
| Size of the three trees on `d7613d430` | `Token` 78 files / 1,189 mentions / 394 `&Token`; `AstExpr` 186 / 4,861 / 1,659; `EvalValue` 161 / 2,027 / 121. |
| Side finding (`rc_e`, `rc_f`, `sunk_f` … `sunk_j`; B0, and the seed on four of them) | A closure whose capture list holds only reference parameters is accepted by `with_mut`'s `sink` parameter; add one owned capture, or hand it to a non-generic `sink` parameter, and the same capture is E0909. §4. |

## 1. Q1 — what replaces the byte-identical-C gate

1. **VERDICTS-39 §3's gate is withdrawn for 3c, 3d and 3e.** It compared one compiler's output for two trees. A retype
   changes the tree's types, so that output differs: each holder's type key rehashes, a field read goes through the cell
   payload (`tok->_u42_.f`), an `Rc.clone` is a call into a one-line body where the `ref` copy was an inline incr, the
   124 runtime borrow asserts on token parameters go with the `ref` type, and a `&` scrutinee reshapes the match.
   *Why: "a `ref` copy and an `Rc.clone` lower to the same incr" is true of the count bump and was never true of the
   text. The gate tested the input, and the input is what the PR changes.*
2. **The replacement is compiler-swap identity: the same tree, two compilers, `cmp`.** B0 is stage 1 of the merge base,
   B1 stage 1 of the PR tree. Both compile the PR tree's `src/main.yo` in the same directory with the fixpoint's
   stage-2 command line, and the two C files are byte-identical. No normalization, no allowance. **Measured for 3c:
   identical over all 141,510,372 bytes, and over the 150 programs of `tests/codegen-bootstrap` (§0).**
   *Why: a compiler is a function from a tree to C. A retype of its own data that preserves behaviour preserves that
   function, so the outputs are equal for every input, and any differing byte is a behaviour change. The old gate
   never ran the retyped binary; this one tests exactly it. It needs B0 to accept the PR tree, which holds because
   nothing in the retype is seed-gated (R: B0 checks T1 274/274).*
3. **The fixpoint stays, and with decision 2 it closes the chain** B0 ≡ B1 (swap) ≡ stage 2 (fixpoint). The fixpoint's
   stage-2 C is B1's output on the PR tree, so the swap costs one extra emit: B0 with the same command line.
4. **A retype PR that fails the swap is not a retype.** The differing behaviour is found, split into its own PR (a fix,
   or a change with its own tests) and merged first; the retype is regenerated on top. It is never accepted with a
   "the diff is only …" note. *Why: 3d and 3e are 4,861 and 2,027 mentions; "almost identical" is not reviewable at
   that size, and identical is.*
5. **Identity does not cover memory safety, so an ASan run of the retyped compiler is a gate.** The PR tree's stage-2 C
   is built with `-fsanitize=address` and runs `check src/main.yo`; any AddressSanitizer report fails.
   *Why: the retype turns counted copies into borrows and moves. In 3c, 353 inline incr sites vanish with no clone
   call replacing them (−663 + 310): those copies are now `&` scrutinees, lent parameters and last-use moves. Under
   `ref` each was safe by its count; now each rests on the checker, which has open clusters, and the `ref`-era runtime
   backstop on token parameters is gone. A use-after-free that happens not to change the output passes decisions 2–3.*
6. **The −663/−168 asymmetry is explained in kind, is not reconciled to the unit, and blocks nothing.**
   - −310 of the −663: an inline incr became a call into the handle's one-line `clone` body (175 → 485 call sites).
     Their drops stay inline, so decr sites do not move with them.
   - −353 net: inline sites with no clone call in their place, which is copies that became borrows or moves (the 41
     `&` scrutinees, the hoisted keys, last-use moves). They take decr sites with them, but not one for one: a
     scope's drop list is repeated at every exit, and a lent parameter had no caller-side drop to lose.
   - The decr delta is mostly respelling: 1,092 NULL-checked `ref` drops out, 924 unchecked `Rc` drops in.
   - 243 of the 600 insertions (`get` → `get_cloned`) move no site: the copy was inside std's body before and after.
   *Why: site counts describe lowering, not balance. Balance is a property of a run, and decisions 5 and 7 test a run.*
7. **Leaks are judged on one input, and any growth fails.** The ASan builds of B0's C and B1's C both run
   `check src/main.yo` on the PR tree with `detect_leaks=1`. B1's LeakSanitizer summary may not exceed B0's in
   allocations or in bytes. If B1's is empty, B0's is not needed.
   *Why: the compiler carries tracked leak debt, so a verdict is only meaningful as a difference, and a difference is
   only exact when both binaries did the same work. The rehearsal's `asan.sh` runs each binary on its own tree; the one
   change is the `cd`.*
8. **One static tripwire replaces VERDICTS-39 §4's "`Rc.clone` sites ≤ store sites": incr conservation.** Inline
   `__yo_incr_rc` occurrences plus call sites of the handle's `clone` body must not rise between T0 and T1 (same
   compiler, B0). 3c: 8,134 + 175 = 8,309 → 7,471 + 485 = 7,956. A rise means some site gained a count bump that
   replaced none; each such site is named in the PR body before merge.
   *Why: it is the one count that has a direction. A fall is copies becoming borrows (decision 5's job); a rise is a
   copy that did not exist.*
9. **RSS is gated as a swap, and only as a swap.** `check src/main.yo` on the PR tree under `/usr/bin/time -v`, B0 and
   B1: B1's peak may not exceed B0's by more than 2%. The tree-against-tree number (the rehearsal's +1.1%) is reported
   and never gated. 3c measures +0.19% on the swap and +0.9% from the tree (§0).
   *Why: the cell and the `ref` object have one layout (§0), so the retyped binary has no reason to hold more; two
   runs of one binary agree within 0.05% (R: 1,902,216 / 1,903,040 and 1,923,784 / 1,924,020 KB), so 2% is forty
   times the noise and ten times 3c's own swap delta. What the checker spends on the new source is VBD's cost,
   re-baselined under the standing rule (maintainer, 2026-10-22).*
10. **The allocation count is predicted in the PR body and read off develop's ratchet job (Tier 3).** Prediction rule:
    51,000 allocation calls per inserted clone (V2c measured +106.6M for ~2,100), so 3c is about +0.4%. A reading more
    than one point above the PR's prediction is investigated before the next retype PR merges; it is not re-baselined
    on sight. *Why: the counting build costs about an hour per PR in Tier 1 and develop's battery runs it anyway. The
    case it guards, a hand rewrite that rebuilds a node (`Rc.new(n.*.clone())`) where the handle was shared, appears
    here and nowhere else: the output is identical and only the work grows.*
11. **`scripts/cli-diff-test.sh` runs with B1 on every retype PR and the PR records no golden.** *Why: `Token` is what
    every diagnostic prints and `AstExpr` what `yo fix` and the formatter rewrite. A re-recorded golden in a retype PR
    is a behaviour change by definition (decision 4).*
12. **The tree-against-tree emit-diff stays in the PR body as a readout**: bytes, function count, the incr/decr/clone
    numbers of decision 8, and the changed line shapes by class (`vbd-logs/retype/emit/pf.linediff.txt`'s form).
    *Why: it is what a reviewer reads to see that the change is the type and nothing else; it decides nothing.*
13. **3d and 3e carry the whole list unchanged**, with the `tests/internal` selection of §2 per tree. Thresholds do not
    scale with the tree. *Why: every gate above is an identity or a "no growth"; none of them has a size in it.*
14. **Cost and schedule.** Beyond today's Tier 1: two emits by B0 (the PR tree for G3, the merge base for G5's
    binary; 22 min each on a quiet box, 52 on today's), the 300 small compiles of G3b (about 25 min at six jobs), two
    ASan builds and runs (about 1.5 h in two slots, beside the `tests/internal` files), and two timed checks that
    Tier 1 runs anyway. 3c still merges on day 2.
    The RSS/wall gates dropped on 2026-11-05 stay dropped; decision 9 is a leak tripwire, not a perf gate.

## 2. The gate list for 3c, 3d and 3e

T0 = merge base, T1 = PR tree, B0 = stage 1 of T0, B1 = stage 1 of T1 (both `yo build --std-path ./std` by the seed).
Every command runs in T1's directory unless it says T0. A gate fails as written; there is no "explained" pass except G8.

| # | Gate | Command | Fails when |
| --- | --- | --- | --- |
| G1 | checks | `B1 check ./src --std-path ./std`, `B1 check ./std --std-path ./std`, `B0 check ./src --std-path ./std` | any file fails under either binary |
| G2 | fixpoint | `S1=B1 P=<p> bash scripts/bootstrap/fixpoint_only.sh` | rc ≠ 0 (stage 2 ≠ stage 3, or hollow > 0) |
| G3 | **compiler swap** | `YO_MAIN_STACK_MB=4096 B0 compile src/main.yo --optimize 2 --emit-c --skip-c-compiler --std-path ./std -o /tmp/<p>_swap`, then `cmp /tmp/<p>_swap.c /tmp/<p>_stage2.c` | `cmp` rc ≠ 0 |
| G3b | swap, corpus | B0 and B1: `compile <f> --emit-c --skip-c-compiler --std-path ./std` for every `tests/codegen-bootstrap/*.yo` (150 programs with a `main`; `probe-64/swap-corpus2.sh` is the loop), comparing stdout, stderr and rc | any pair differs |
| G4 | ASan | `clang -std=c11 -fno-strict-aliasing -fwrapv -w -O1 -g1 -fsanitize=address -fno-omit-frame-pointer` on `/tmp/<p>_stage2.c`; then `ASAN_OPTIONS=detect_leaks=1:malloc_context_size=12 YO_MAIN_STACK_MB=4096 <asan-B1> check src/main.yo --std-path ./std` | any `ERROR: AddressSanitizer`; rc ≠ 0 for a reason other than the leak summary |
| G5 | leaks | G3's command line run by B0 **in T0** gives the merge base's stage-2 C; the same ASan build of it, run **in T1** on the same file; compare the two `SUMMARY: AddressSanitizer: … leaked in … allocation(s)` lines | B1's allocations or bytes exceed B0's |
| G6 | swap RSS | `/usr/bin/time -v B0 check src/main.yo --std-path ./std` and the same with B1 | B1's maximum RSS > 1.02 × B0's |
| G7 | diagnostics | `YO_SELF_BIN=B1 bash scripts/cli-diff-test.sh` | any GOLDEN-DIFF; any `--record` in the PR |
| G8 | incr conservation | on B0's C for T0 (G5's) and for T1 (G3's): `grep -o __yo_incr_rc \| wc -l` plus the call sites of the handle's `clone` body | the sum rises and the PR body does not name each added site |
| G9 | `tests/internal`, leak verdict on | one file per `yo test` call, `YO_TEST_LEAK_VERDICT` unset, with B1 | a file fails that passes with B0 on T0 |
| G10 | hygiene | tree-built `yo fmt --check` on the changed files, `scripts/check-issue-refs.sh` | as today |

G9's files (cap 8, the rest to develop's battery, named under Deferred):

- **3c:** `parser`, `error`, `value`, `await_analysis`, `effect_analysis` (they build or print a `Token`), `binding`,
  `initialization_assignment`, `memory_safety_paths` (the drop family).
- **3d:** `binding`, `assignment`, `suspension_analysis`, `initialization_assignment`, `await_analysis`,
  `effect_analysis` (the six that name `AstExpr` most), `parser`, `ast_reflection`.
- **3e:** `value`, `context`, `assignment`, `env_lookup`, `expr_info` (among the files that name `EvalValue` most;
  `module_invalidation` is left to develop's battery for its shared `/tmp` fixtures), `quote_macro_eval`,
  `macro_helpers`, `binding`.

Readouts in every retype PR body (no threshold): C bytes and function count T0 → T1; the changed line shapes by class;
insertions by kind; hand sites (expected 0, decision 16); the tree-against-tree RSS; the predicted allocation delta
(decision 10). Tier 3 then reads develop's ratchet job against that prediction.

Not gates: byte-identical C between T0 and T1; the decr count; wall time; `live_census_t.py` (stale, §0).

## 3. Q2 — the hand sites and decision 33's markers

15. **The markers stay retired; the hand sites stay hand sites.**
    - **The count does not grow with the tree.** The shape needs a `RefCell` global written from a function that holds
      the handle by reference. The census that finds 13 of 3c's 15 closure sites finds 15 for `AstExpr` and 3 for
      `EvalValue` (§0). With 3c's miss rate and its one-offs: **3d about 20 to 30 hand sites, 3e about 5 to 10.**
      `EvalValue` is passed by value almost everywhere (121 `&EvalValue` against 1,659 `&AstExpr`), so 3e's bulk is
      plain clones, which the tool spells.
    - **The mechanical spelling is worse code.** `{ tok : Rc.clone(tok) }(s) => s.insert(key_of(&tok))` checks (probe
      `rc_c`) and needs the marker (probe `rc_d`, E0914). It captures a handle, bumps and drops a count, and adds a `&`
      that the hoisted form does not have: `k := key_of(tok); g.with_mut({ k }(s) => s.insert(k))`.
    - **The tool is the expensive place to be wrong.** A tool defect costs a 38-minute build and a 16 to 66 minute pass,
      and two of the rehearsal's worst passes were capture-list spellings (fix 10: 213 files stopped evaluating; fix
      13: 219). The marker port reopens exactly that code, for about 30 sites.
    - **The hoist changes nothing a program can observe.** The key was the first thing the closure evaluated; it now
      runs before the cell's borrow flag is set instead of after. A key function that read the same cell would have
      panicked before, so none does. Gate G3 confirms it per PR.
    *Why: a never-merged tool earns a feature when the feature saves more than it risks. Thirty edits of two lines do
    not.*
16. **The hand sites leave the retype PR: one prep PR per tree, merged first.** Its content is the hoists, the
    `{ x : &x.* }` capture lists for `RefCell.with`, and the tree's one-offs (3c: the for-desugar site, the two
    `lsp/references` loops). It is valid on develop before the retype (probe `prep_on_ref`; the three commits apply
    to `d7613d430` in order). Its gates are G1, G3
    (B0 = stage 1 before the prep PR, B1 = stage 1 of it, which is then the retype's B0), the `tests/internal` files
    that import the touched modules, and G10. The retype PR that follows holds the declaration, the constructor
    script's output, the folded writes and the tool's output, and reports 0 hand sites.
    *Why: twenty hand lines are reviewable alone and invisible inside +1,168/−1,086; the retype PR becomes
    regenerable on any tip, which is the house rule for a sweep; and the tool then runs on a tree where it has
    nothing to skip. 3c's prep PR may merge now: its three commits (`741fad954`, `9c15fd66c`, `c93f24f09`) edit text
    that is on develop today.*
17. **A copy the prep PR hoists is written as the copy it is today** (`site_expr := e.*`), and the tool spells it
    `Rc.clone(e)` in the retype (its fix 9 covers a copy read through `r.*`). *Why: the prep PR must check before the
    retype, where `Rc.clone` of a `ref` handle does not exist.*
18. **VERDICTS-39 §4's migration rule gains one clause:** a closure handed to a `sink` parameter captures values,
    never the handle's reference; what it reads from the handle is computed before the call. A closure handed to a
    lent parameter (`RefCell.with`) reborrows: `{ x : &x.* }`.
19. **The tool gets one change: it lists what it skips.** Since fix 13 the recorder passes over a reference binding's
    capture in silence, so the sites surfaced one `check` round at a time (`check-swept-2`: every file stopped at
    `expr.yo:2817`). It prints them as "left as written: a reference captured by a closure" with the callee's
    parameter mode. *Why: the list is the prep PR's worklist for 3d and 3e, and it costs no rewrite logic.*
20. **Tripwire: 60.** If the tool lists more than 60 sites of the sunk shape in one tree, the lane ports the sunk-capture
    spelling of probe `rc_c` with its markers before going on, and says so in the PR. *Why: at about four minutes a
    site, sixty is where hand work meets the cost of one tool build, one pass and one likely repair. Below it the
    port loses; the estimate says 3d is at half of it.*
21. **Finding the sites before the tool runs:** `python3 probe-64/closure_census.py <tree>/src <Type>` prints the
    parameter-bound ones (a lower bound); the rest come from decision 19's list on the first pass.

## 4. Side finding (to file before 3d; the lane does not depend on it)

22. **Decision 38 A ("a second-class value is never moved into a by-value parameter") is enforced unevenly on
    closures.** `tok` and `other` are reference parameters; which binary ran which probe is in `results.txt`, and B0
    and the seed agree wherever both ran:
    - accepted by `RefCell.with_mut`'s `sink(body)`: `{ tok }`, `{ tok : &tok.* }`, `{ tok : &tok.*, other : &other.* }`
      (`rc_f`, `rc_e`, `sunk_g`). `{ tok }` is the spelling E0901's own help recommends;
    - E0909, naming the capture `tok : &tok`: the same list with one owned capture added, `{ tok : &tok.*, other :
      Rc.clone(other) }` and `{ tok : &tok.*, pre }` (`sunk_f`, `sunk_h`);
    - E0909: `{ tok }` handed to a non-generic `keep :: (fn(sink(f) : Impl(Fn() -> u32)) -> Impl(Fn() -> u32))(f)`
      (`sunk_j`), and a reborrow of a local handed to it (`sunk_i`). The plain escape is closed.
    - `with_mut` is not among `_param_accepts_second_class`'s exceptions (`src/evaluator/calls/helper.yo`), so by the
      rule's letter the accepted forms are a hole; by the "a generic callee is checked per call" argument the rejected
      mixed forms are a wrong rejection. One of the two is wrong, and no exploit was found here (one attempt).
    - **Action:** the `modes` lane files it with the six probe sources: as `issues/2026-11-16-…` with a severity if
      the rule's letter stands, as `issues/questions/` with a recommendation if the per-call reading is the intent.
    - **Until it is ruled on, the retype writes no reference capture into a `sink` closure**, even where it checks
      (decision 18 says so already), and the tool's fix 13 stays. If the per-call reading is confirmed, `{ tok }`
      becomes the one-token spelling for a closure with nothing but reference captures, and decision 20's port, should
      it ever be needed, starts from that instead of from the markers.
    *Why: tool #6 spelled 18 such lists and one failed; the 17 that passed rested on whichever reading is the accident.
    The hoist rests on neither.*

## 5. Plan text edits

- **`plans/handover/VBD_RELEASE_SCHEDULE.md`**, new **§5i. Decided 2026-11-16**, decision 54: "**The retype's gate is
  compiler-swap identity, not a byte-identical emit-diff between trees (VERDICTS-64).** The merge base's stage 1 and
  the PR's stage 1 compile the PR tree to byte-identical C; beside it the fixpoint, an ASan run of the retyped compiler
  with no report, a same-input leak comparison with no growth, the swap RSS within 2%, and `cli-diff-test` with no
  re-record. The incr/decr site counts are a readout with one tripwire (inline incr sites plus `clone`-body call sites
  do not rise). The hand sites the local tool cannot spell land first as a prep PR per tree; decision 33's markers stay
  out of the tool unless one tree lists more than 60 sunk-closure sites."
- **Same file, §5f decision 37, "Target type" bullet:** "A `ref` copy is already an increment, so the gate is a
  byte-identical emit-diff." becomes "A `ref` copy is already an increment, so the retyped compiler behaves as the
  old one; the gate is compiler-swap identity (§5i decision 54)."
- **Same file, v0.2.79 row:** after "with a local, never-merged `rc-clone` tool binary" add ", each behind a prep PR
  that hoists the hand sites and gated by compiler-swap identity (§5i decision 54)".
- **`plans/handover/V5_PART_B_CLASSIFICATION.md`:** line 17's "`Rc(S)` unless the emit-diff shows a plain struct
  within noise" becomes "`Rc(S)` (3c measured one layout for the cell and the `ref` object; the plain struct was not
  tried and is not a v0.2.79 item)". In the "Batches (2026-11-09)" note add: "Gates for 3c–3e: VERDICTS-64 §2. Hand
  rule: VERDICTS-39 §4 plus VERDICTS-64 decision 18."
- **`plans/VALUES_BY_DEFAULT.md` §V5**, under "Amended 2026-11-09": "**Amended 2026-11-16 (schedule §5i decision 54):**
  the three trees are gated by compiler-swap identity; their emitted C differs from the base's by construction (new
  type keys, payload reads, `clone` calls)."
- **`.github/instructions/testing.instructions.md`**, after "Emit-diffs must pin `YO_STD`": "**A refactor of the
  compiler's own data is gated by a compiler swap, not by an emit-diff of two trees.** Build stage 1 of the merge base
  and of the branch, compile the BRANCH tree's `src/main.yo` with both in one directory (the fixpoint's stage-2 command
  line), and `cmp` the C. Two trees under one compiler differ whenever a type changed; two compilers on one tree
  differ only when behaviour did."
- **`vbd-logs/retype/PLAN-3c.md`:** "Expected emit-diff" is replaced by decisions 1, 2, 6 and 8; "Gates (the real PR)"
  by §2's table; step 2 of "Regenerating" drops the three hand-site cherry-picks (they are on develop through the prep
  PR); a new first section "Prep PR" names the three commits.
- **`v0273/pr/retype-3c.DRAFT.md`:** Summary's last bullet becomes "no hand site: the 17 landed in #<prep>".
  Verification's emit-diff line becomes two lines, "compiler swap (B0 vs B1 on this tree, `src/main.yo` and
  `tests/codegen-bootstrap`): byte-identical" and "tree-against-tree readout: …"; add the ASan, leak, swap-RSS,
  `cli-diff-test` and incr-conservation lines; Deferred gains "the allocation-count reading on develop's ratchet job,
  predicted +0.4%".
- **VERDICTS-39 §3 "Gates per PR" and §4's last sentence** are read as amended by decisions 1–8 and 18 here (no
  rewrite of the record).

## 6. Not verified here

- The ASan run and the leak comparison (G4, G5): the rehearsal's `asan.sh` was still building when this was written.
  If B0's own summary is not stable across two runs on one input, G5's bound becomes "no new allocation stack through
  the cell's constructor"; the lane decides that from the first pair of runs and records it in `STATE.md`.
- `cli-diff-test` with B1 (G7), and G9's files with the leak verdict on.
- That the three hand-site commits check on develop as a tree: the probe covers the two closure shapes on a `ref`
  struct, not `lsp/references`' loops or the for-desugar site. The prep PR's own G1 is the test.
- The 3d/3e estimates are a text census of fn parameters. Arm bindings under `match(&e, …)` that a `with_mut` closure
  reads are not counted; decision 20's tripwire is there for that.
- The 51,000-calls-per-clone rate is V2c's, measured on a different tip.
- The swap was run without `--optimize 2` (the rehearsal's emit flags), not with the fixpoint's command line, and
  B0's side is the rehearsal's file, not a run of mine.
- The +0.19% swap RSS is one run of B0 on T1 against two of B1; its cause was not looked for (3.6 MB).

## 7. Actions, with owners

1. **Retype lane, now:** open 3c's prep PR from `741fad954`, `9c15fd66c`, `c93f24f09` on the tip (G1, G3, its
   `tests/internal` files, G10). It may merge in v0.2.78's main window or on day 1 of v0.2.79.
2. **Retype lane:** change `asan.sh` to run both binaries in T1; add the B0 emit with the fixpoint's command line to
   the gate script; make the tool list skipped reference captures (decision 19) on its next rebuild.
3. **Retype lane, 3c's real PR (day 2):** §2's table, in the PR body in that order.
4. **Retype lane, during each retype's gates:** write the next tree's prep PR from the census and the tool's list.
5. **`modes` lane:** file the E0909 finding (decision 22) with `probe-64/src/{rc_e_reborrow_sunk,rc_f_named_ref_sunk,sunk_f_mixed_clone_and_ref,sunk_g_two_refs,sunk_h_mixed_owned_string,sunk_j_named_ref_escapes}.yo`.
6. **Coordinator:** apply §5 in the next plans PR.
