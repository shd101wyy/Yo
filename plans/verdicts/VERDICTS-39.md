# VERDICTS-39 — V5 part B "src PR 3" and the parser drop leave v0.2.77: the small R/L groups ride v0.2.77/v0.2.78 as short PRs, the three big trees (`AstExpr`/`EvalValue`/`Token` → read-only `Rc`) and the parser drop open v0.2.79. Nothing in it is seed-gated. The count stays 12 expected; the +1 risk moves onto v0.2.79.

**Binding, 2026-11-09.** Read against `origin/develop` at `e769f6b0d` (#1842, the retirement), `plans/handover/VBD_RELEASE_SCHEDULE.md` (rows v0.2.75–v0.2.79, §3, §4, §5e decision 24, §5f decisions 27–36), `plans/VALUES_BY_DEFAULT.md` §V5 ("Split of 2026-11-02", "Part B: the three classes", "Generation B", "After V5"), `plans/handover/V5_PART_B_CLASSIFICATION.md`, the bodies of #1707, #1788, #1813, VERDICTS-24 and VERDICTS-38, `src/evaluator/exprs/_expr.yo` (the BK_REF/BK_ATOMIC arms and the #1707 warning), `src/token.yo:34`, `src/expr.yo:479`, `src/value.yo:46`. Counts are `git grep` over the tip. GitHub code search over the six README repositories. No repository edit, no build, no `check`.

Standing preferences applied: the seed is the only gate; no scaffolding in the bootstrap chain (no src-only exemption for `ref`); a broad hand-written `src/` rewrite never stays open across a tree-wide regenerated sweep or another broad rewrite; a cut's date is not moved by work that no seed needs.

---

## 0. Positions

1. **Not seed-gated, verified (§1).** The parser drop is a tree-side rule: the tree binary cannot reject `ref(` until the tree it compiles (src, std, tests) is `ref`-free, and no seed property is involved. The seed must only keep ACCEPTING `ref` while src declares it, which every seed through v0.2.78 does. The retype of the three trees to `Rc` was already compiled by the v0.2.75 seed in #1788's `tests/origins/model.yo` (`Ty :: Rc(TyE)`, `Node :: Rc(NodeE)`), and `Rc` over `__yo_cell` is in v0.2.76. Decision 28's clause "it needs a seed carrying the ref-declaration migration" is an ordering fact misfiled as a seed gate; §7 corrects it.
2. **Placement (Q1): the three big trees and the parser drop are v0.2.79's first PR chain; the small groups land earlier as short PRs (§2).** v0.2.77 cannot take a 185-file evaluator retype beside S1 (the seed's long pole) and G2 without delaying FORCED #4 for nothing a seed needs. v0.2.78 is already the heaviest window of the tail (deref Gen B, S2's prelude rewrite and sweep, S3, G3, kebab-case last) and FORCED #5; a hand-written 185-file branch open across S2's regenerated sweep and the 120-file rename repeats #1813's two develop merges and its merge-induced S1. v0.2.79 is cadence, light, and nothing is stacked on it. **No release is added:** v0.2.79 exists already; the drop needs no seed, no `--migrate` mode and no new README stage. The pessimistic +1 ("the drop misses v0.2.79's bounded wait → v0.2.80") replaces nothing and sits beside the existing "S1 misses v0.2.77" +1.
3. **Split (Q2): four PR groups by conflict surface, not by class (§3).** 3a, the off-path records (~24 declarations in build_runner, manifest, module_manager, target, skills, lsp, main, utils, types, verifier): a v0.2.77 rider if an agent is idle, never a cut gate, else v0.2.78. 3b, the evaluator/codegen records (~47: context.yo, the async/suspension/effect analysis records, the codegen registry entries, `YoError`/`ExitWith`, `Arm`, `Substitution`, `MethodEntry`, `LocalBorrowInfo`, `DocState`, `VcSort`/`VcQuery` as the `Rc`-enum rehearsal): v0.2.78, as several one-to-two-day PRs between deref Gen B and kebab-case, each rebased on the tip at merge. 3c `Token`, 3d `AstExpr`, 3e `EvalValue`: v0.2.79, in that order (leaves first), each its own PR, written on the post-rename tip. The parser drop follows 3e; K7/K4 follow the drop. Order against the sweeps: the two mechanical sweeps (deref Gen B, `--migrate unsized`) regenerate on whatever tip they meet and cost nothing to redo; the hand-written groups never wait on them and never stay open across them.
4. **Target type (Q3): read-only `Rc`, confirmed; no design pass (§4).** A `ref` handle copy is already a count bump, so `Rc` is runtime-identical and the gate is an emit-diff, not a perf pass. The three trees have holders of unbounded lifetime (`ExprInfo`, env defs, the specialization caches, `macro_expansion`, diagnostics' tokens), and decision 43's references are second-class and unstorable, so `&AstExpr` is the PARAMETER spelling (R1, `match(&e, …)`) and `Rc` the storage. Plain owned enums (deep copies) and `Box` (one owner) are rejected. `Token` stays `Rc(TokenData)` unless the lane's emit-diff shows a plain struct within noise.
5. **Tooling finding: `rc-clone` is retired (§1).** #1842 deleted the mode that inserted #1813's 476 `Rc.clone`s, and E0901 has no per-diagnostic repair. The big-tree lane builds a local, never-merged tool binary (the tip plus the `rc-clone` hunks of #1842 reverted), exactly as deref Gen B uses a local deletion binary. The retirement is not reopened.
6. **Now, in v0.2.77 (Q4): only three small things (§5).** The two test files PR 3 (std) unblocked, `tests/error_source_chain` and `tests/http/http`; the VERDICTS-24 (a) rows when their fix lands; and the user-facing docs/skills sweep (K7/K4) as a docs-only lane that may start any time and lands before the drop. **Not** the kept-list test deletion (those tests pin arms that src's 74 types still exercise), **not** a new warning (#1707's already names the removal), **not** a src-only exemption.
7. **Decision 37 (§7)** carries the row and list amendments; VERDICTS-24's "v0.2.77's parser drops `ref`", #1788's "Kept for the v0.2.77 parser PR" heading and the §4 row 53 are re-pointed to v0.2.79.

---

## 1. Verified facts

| Claim | Verified | Where |
|---|---|---|
| src still declares 74 `ref` types | **Yes.** 79 `:: ref(`/`:: atomic(` lines in `src/*.yo`, minus 4 diagnostic-text strings in `diagnostics_registry.yo` and 1 comment: 74 declarations, all `ref`, none `atomic`. std: none. | `git grep -E "::\s*(ref\|atomic)\("` |
| The three trees' footprint | `AstExpr` 185 files / 4,557 mentions; `EvalValue` 161 / 2,011; `Token` 78 / 1,080; `YoError` 26 / 167. | word-grep over `src/*.yo` |
| Classification of the three | All **R**, "V4's shared tree: read-only `Rc`"; `Token` R with "939 references: `Rc(S)` candidate if the copies cost" and one write (`mark.module_path` on a freshly synthesized token) to fold into construction. | `V5_PART_B_CLASSIFICATION.md` rows 300, 350, 364, 370 |
| `is_reference_semantics`/`is_atomic_rc` sites alive | 160 lines today (the plan's "527 in 73 files" predates W6b and part B). None is dead while src declares `ref`. | grep |
| Seed gate for the parser drop | **None.** The BK_REF/BK_ATOMIC arms in `_expr.yo:946/999` are the tree's; rejecting there needs only a `ref`-free tree. The seed (any of v0.2.76–v0.2.78) accepts and warns. | `_expr.yo` |
| Seed gate for the `Rc` retype | **None.** `Rc(enum)` recursive trees compiled under the v0.2.75 seed in #1788 (`tests/origins/model.yo`); the v0.2.76 seed carries `Rc` over `__yo_cell` (cells Gen B). | #1788 body |
| Blockers the classification doc named | The HashMap plain-data-value fix **landed** (`issues/fixed/2026-11-05-a-hashmap-of-a-plain-data-struct-without-copy-cannot-insert.md`); `_LiveVar`/`_LiveWalk`'s #1765 is in the v0.2.75 seed. `DocState` waits only for "the LSP batch" (3b). | tree |
| `rc-clone` tool | **Retired** by #1842 (`e769f6b0d`): `src/main.yo` keeps only `"deref"`; `migrate_rc_clone_on` is gone from `closure.yo`; the mode's hooks (107 deleted `rc_clone` lines across `match.yo`, `begin.yo`, `utils.yo`, `expr_info.yo`, `closure.yo`, `main.yo`) are in that one commit. No E0901 per-diagnostic repair exists. | `git show e769f6b0d` |
| README projects `ref`-free | raylib-yo, tetris-yo, http-server-demo-yo, markdown-it-yo, markdown-yo: **0** hits for `ref(struct` and `ref(enum`. yo-http-benchmark: search rate-limited (last push 2026-11-05, the stage-1 day). Verify it on v0.2.78's `module-names` README stage; no new stage is needed. | GitHub code search |
| Tests still on `ref` | 50 files / 150 matching lines (comments included); #1788's census: 147 declarations in 32 files + 14 cli cases, of which the kept list is the bulk, 2 files are PR 3's (now unblocked by #1791), 4 rows wait on fixes, 1–2 on VERDICTS-24 (a). | #1788 body |
| Policy | "No deprecation windows" is about compat shims. The #1707 warning is the Gen A/Gen B seed mechanism the maintainer approved; it names no release ("will be removed"). Living two releases longer adds no scaffolding; a src-only exemption WOULD, and is rejected. | `_expr.yo:954` |

---

## 2. (Q1) Placement and the count

### Why not v0.2.77

- v0.2.77 is FORCED #4 for exactly two things, decision 49 S1 and G2's desugar retarget. Neither needs `ref` gone, and the drop needs no seed. Putting a 185-file retype on the critical path buys the next seed nothing and costs days to a week while S1 (the long pole, behind G2) is landing in the same evaluator files.
- Every lane in flight (S1a–S1g, G2, O-3…O-6, P1/P2/P4/P8/P9, the match-binding-origin fix) edits the evaluator. #1813 (87 declarations, 274 files) needed two develop merges and produced one merge-induced S1 (`issues/fixed/2026-11-06-a-merge-put-the-fused-awaits-fields-outside-the-state-machine-struct.md`). A 185-file branch across this window would do worse.

### Why not v0.2.78 for the big trees

- v0.2.78 is FORCED #5 and the heaviest window of the tail: deref Gen B first, then S2 (the prelude's owning pointers over `?Sized`, L2, and the `--migrate unsized` sweep of std/src), S3, G3, P5/P7/P12/G-C, and kebab-case last. S2 "often surfaces one seed-gated fix" by the schedule's own rule. A hand-written big-tree branch there would either wait for S2's sweep and kebab's rename (then it is v0.2.79 work anyway) or stay open across them (rejected).
- The ordering constraint is asymmetric: the deref and unsized sweeps are tool-generated and regenerate on any tip in minutes; the retype is hand-written per site. Hand-written work goes in short PRs on a quiet tip; it never sits under a regenerated sweep.

### Why v0.2.79

- Cadence, no seed role, nothing stacked on it, and its planned content is small (three mode retirements, L3, P6, P7's std half, G-D, the close-out). The retype lane gets the whole window and a post-rename, post-S2 tip, so each of 3c/3d/3e is written once in its final spelling.
- The one cost is that the 160 `ref` arms and the kept-list tests live about two more weeks. S2's `Box`/`Rc`/`Arc` rewrite and P5 `Rc(&T)` do not touch `ref` arms (a `ref` type is not an `Rc`), so no new code is written against them in the meantime beyond what already exists.

### Count

- **Expected: 12, unchanged** (v0.2.68–v0.2.79). The drop has no mode and no README gate beyond "`ref`-free projects", which is already true for five of six and is checked for the sixth on v0.2.78's README stage.
- **Cut rule for v0.2.79:** it waits for the parser drop until **2026-12-19** at the latest. Past that, the drop opens v0.2.80 (a cadence release, no seed) and the count is 13.
- **Pessimistic:** 13 if S1 misses v0.2.77 (everything moves one; the big-tree window moves with it, no compounding); 14 if, in addition, the drop misses its bounded wait.

---

## 3. (Q2) The split and the order

**By conflict surface, each group a short-lived PR (open → gated → merged inside a few days), never one long branch.**

| Group | Declarations | Release | Order inside the window |
|---|---|---|---|
| **3a — off-path records** | `BuildOptions`, `DAGNode`, `StepResult`, `ExecutionContext` (build_runner); `ManifestModule`, `ManifestDependency`, `Manifest`, `ImportRoot`, `UnavailableImport`, `ImportRoots` (manifest); `DefDiff`, `RebindEntry`, `RevalPlan` (module_manager); `TargetInfo`; `SkillCopyCounters`; `AnalyzeOutcome`, `DocState` (lsp); `CcArgv`; `OwnedKeys`; `IntRange`; `AdoptedExternCType`; `FlowOptions`; `VcQuery`; `VerifyTask` — ~24 | v0.2.77 as a rider if an agent is idle (never a cut gate); otherwise the first days of v0.2.78 | any time; these files are outside S1/G2/O/P |
| **3b — evaluator/codegen records** | context.yo ×7 (`ComptimeFnCacheEntry`, `SpecializedFunctionCacheEntry`, `ArgEntry`, `VarArgEntry`, `ArgValues`, `ImplPendingField`, `ImplInFlight`); `AwaitPoint`, `CapturedVariable`, `AwaitAnalysisResult`; `SuspensionPoint`, `SuspensionCapturedVariable`; `EffectCapturedVariable` (read-only `Rc`, recursive), `EffectAnalysisResult`, `ParamMutationMask`, `_MspCtx`, `_GrCtx`; `BindingResult`; `PendingDefEval`; `SynthesizeOptions`, `TypePair`; `LocalBorrowInfo`; `AnonModuleResult`; `MethodEntry`; `Evaluator`; codegen ×16 (`CrossBoundaryResult`, `_LiveVar`, `_LiveWalk`, `OverlappingSlot`, `OverlappingStorageResult`, `EffectFieldMapping`, `SyncParamSlot`, `AsyncBlockStructInfo`, `_MatchLabels`, `_TypeWalkEntry`, `CodegenTypeEntry`, `CodegenExternFnEntry`, `CodegenFunctionEntry`, `ImplClosureCallInfo`, `DynImplEntry`, `ChunkRange`, `RuntimeStructField`); `YoError`, `ExitWith`; `Arm`; `Substitution`; **`VcSort`** (the `Rc`-enum rehearsal, 4 files / 182) — ~47 | v0.2.78 | after deref Gen B merges; as 4–6 PRs by file family (codegen registry; async state machine; context.yo; the analysis records; `YoError`+`Arm`+`Substitution`; `VcSort`); each merged before kebab-case opens. S2's `unsized` sweep regenerates over whatever has merged; a 3b PR that meets the sweep mid-flight rebases and re-runs `--migrate unsized` on its own new lines. |
| **3c — `Token`** | 1 (78 files) | v0.2.79, first | the leaf: `AstExpr` and `EvalValue` embed it |
| **3d — `AstExpr`** | 1 (185 files) | v0.2.79, second | |
| **3e — `EvalValue`** | 1 (161 files) | v0.2.79, third | holds `AstExpr` (`ExprVal.expr`, `FuncValData.body`) |
| **Parser PR (V5 Gen B)** | E0009 reused, the BK_REF/BK_ATOMIC arms → E0009, the LSP keywords, the vscode grammar, the hints (`recursive_enum`'s), the 160-site re-read ("is a cell payload", set only by the primitive), the kept-list tests deleted or rewritten, the 13 cli fixtures, the effect records' `Copy` | v0.2.79, right after 3e | then K7/K4 close |

**Tooling for 3c–3e.** The lane builds a local tool binary from the tip plus a revert of #1842's `rc-clone` hunks (one commit, 107 lines of hooks across six files), never merged, like deref Gen B's local deletion binary. It is built AFTER kebab-case and S2 merge, so it parses the tip's spellings. Its output is reviewed per site as #1813 did; where the revert no longer applies cleanly, the E0901 list from `check ./src` is the worklist and the clones are hand-placed with the rule in §4.

**Gates per PR:** `check ./src` and `./std`, the build, the fixpoint, byte-identical C for `src/main.yo` against the merge base (the 3b/3c/3d/3e PRs change spelling, not runtime behaviour: a `ref` copy and an `Rc.clone` lower to the same incr), `tests/internal` files that import the changed module, fmt, refs. The RSS/wall gates stay dropped (maintainer, 2026-11-05).

---

## 4. (Q3) The target type, briefly

Read-only `Rc` stands for all three. Four reasons, then the one migration rule:

- **Runtime-identical.** A `ref` handle copy is an incr today; `Rc.clone` is the same incr. The retype changes spelling only, which is why the gate is the emit-diff.
- **Shared ownership is real.** `AstExpr` nodes are held by `ExprInfo` (`macro_expansion`), env definitions, the comptime/specialization caches and `DefDiff`; `EvalValue` by `ValueCell`, `EvalResult` and module bindings; `Token` by every diagnostic. Those holders outlive any one function, and Yo has no arena or `'tcx`-style origin for long-lived storage: decision 43's references are second-class and unstorable (O10's `Escapable` bound), so `&AstExpr` cannot be the storage. `Box` (one owner) and plain owned enums (deep copies of trees at every store) are rejected.
- **What decision 43 changes is the parameter spelling, not the storage.** With R1 (#1805) and `match(&e, …)` landed, a parameter is `&AstExpr`, a match scrutinee is `&`, and only a STORE clones. That bounds the clone count to the stores; the lane's measure is "`Rc.clone` sites ≤ store sites", with the emit-diff as the proof that no copy became a double incr.
- **`Token`:** keep `Rc(TokenData)`. A plain struct would carry two `Rc` fields (`value`, `module_path`) plus four scalars, so every copy would be two incrs and ~32 bytes instead of one incr; the classification row already says "`Rc(S)` candidate if the copies cost". The lane may try the plain struct in 3c and keep it only if the emit-diff and the allocation count are within noise. No design pass is needed; this is a measurement at PR time.

Migration rule for the lane (one line): **a parameter is `&T`; a scrutinee is `&`; a field read through `&self` is a borrow; a store or an escaping return is `Rc.clone`; never a `.clone()` that feeds a write (an `Rc` payload is read-only, E0919, so none exists).**

---

## 5. (Q4) What lands in v0.2.77 now

- **Yes:** `tests/error_source_chain.test.yo` and `tests/http/http.test.yo` (PR 3 std, #1791, landed; #1788 deferred them to it); the VERDICTS-24 (a) cursor-walk rows when their fix merges; 3a if an agent is idle. Each is a short PR, none a cut gate.
- **Yes, as a docs-only lane, any time from now:** the K7 docs sweep (DESIGN §Types/§Reference-Semantics/§Closures/§Testing, MEMORY_SAFETY, ARC, THREAD_SAFETY, PARALLELISM, DYN_DESIGN, STRINGS, TYPE_REFLECTION, DERIVE_TRAITS, both languages) and K4's skills removal, written as "declare a struct; share with `Rc`/`Arc`; `ref`/`atomic` are removed in v0.2.79", with the `REF_REFERENCE_SEMANTICS.md` banner. Docs blocks still parse (`ref` is accepted until v0.2.79). This is conflict-free and takes the docs off v0.2.79's parser PR, which then carries only the skill-tree goldens and the cheatsheet.
- **No:** deleting the 25 kept-list whole-file tests early. They pin arms (`ref(struct) handle is not an Rc`, the runtime borrow flag through a second handle, the ref-cell lend-overlap arm, the P4 pin tests) that the tree binary still runs on src's own 74 types; deleting them is coverage loss on live code. They go with the parser PR.
- **No:** a new or release-naming warning (#1707's text is right and names no release); a src-only `ref` exemption (scaffolding in the bootstrap chain); reopening `rc-clone` on develop.
- **Release notes:** if v0.2.75's or v0.2.76's notes promised the removal in v0.2.76/v0.2.77, v0.2.77's notes carry one Retracted-claims bullet: "`ref`/`atomic` are removed in v0.2.79; the compiler's own 74 `ref` declarations are migrated across v0.2.77–v0.2.79".

---

## 6. Rejected alternatives

- **The parser drop in v0.2.77 with the retype done "in parallel now."** Not seed-needed, conflicts with every lane, delays FORCED #4; #1813's merge-induced S1 is the precedent. Rejected.
- **A src-only exemption so the parser can reject `ref` for users first.** Two readings of one spelling in one tree, and scaffolding to delete later. Rejected (VERDICTS-1's single-semantics rule, AGENTS.md's no-scaffolding rule).
- **Folding the big trees into v0.2.78 ahead of S2.** S2 is the seed-forced content of v0.2.78 and would wait for a 185-file hand-written branch; or the branch would straddle the sweep and the rename. Rejected.
- **One big PR 3.** 74 declarations across 185+ files as one branch is #1813 again at twice the size. Rejected in favour of §3's short PRs.
- **Retyping the trees to owned enums with explicit `clone`, or to `Box`.** §4. Rejected.

---

## 7. Amendments (schedule §5f decision 37; plan and record re-points)

37. **V5 part B's remaining 74 `src/` declarations and V5 Generation B (the parser drop) leave v0.2.77 (Fable consultation #39, 2026-11-09).** The drop is tree-gated, not seed-gated: it needs a `ref`-free src/std/tests, and every seed through v0.2.78 accepts `ref`. Decision 28's "needs a seed carrying the ref-declaration migration" is an ordering fact, not a seed gate, and is read that way from here on.
    - **Placement.** The off-path records (3a, ~24) ride v0.2.77 only if an agent is idle, never as a cut gate, else early v0.2.78. The evaluator/codegen records (3b, ~47, `VcSort` among them as the `Rc`-enum rehearsal) land in v0.2.78 after deref Generation B and before kebab-case, as four to six short PRs. `Token`, `AstExpr` and `EvalValue` (read-only `Rc`, R per the classification) are v0.2.79's first three PRs, in that order, each written on the post-S2, post-rename tip; the parser PR follows the third, then K7/K4. **v0.2.79 waits for the parser PR until 2026-12-19; past that the drop opens v0.2.80 (cadence) and the count is 13.**
    - **Order against the sweeps.** The deref and `unsized` sweeps are regenerated on the tip and never wait for a hand-written group; a hand-written group never stays open across a sweep or the rename.
    - **Tooling.** `rc-clone` stays retired (#1842). The big-tree lane uses a local, never-merged tool binary (the tip plus the mode's hunks reverted), as deref Generation B uses its local deletion binary.
    - **What v0.2.77 still takes from V5:** the two PR-3 test files, the VERDICTS-24 (a) rows when fixed, and the K7/K4 docs/skills sweep as a docs-only lane that may land any time before the drop. The kept-list tests stay until the parser PR.
    - **README projects:** no new stage; the `ref`-free check for yo-http-benchmark folds into v0.2.78's `module-names` stage (the other five show zero `ref(struct`/`ref(enum`).
    - **Count: 12 expected, unchanged.** 13 if S1 misses v0.2.77 (everything shifts one); +1 more only if the drop misses its bounded wait.
- **v0.2.77 row:** the opening clause becomes "Retire the `yo fix` migrations (landed, #1842, every mode except `deref`)"; strike "plus V5 Generation B (the parser drops `ref`/`atomic`; it needs a seed carrying the ref-declaration migration)"; append "V5 part B's remaining 74 `src/` declarations and the parser drop move out (§5f decision 37): 3a may ride here as a rider; the rest is v0.2.78/v0.2.79." The sentence "The parser drop also deletes or rewrites the tests V5 part B kept …" moves to the v0.2.79 row.
- **v0.2.78 row:** after "S2's `--migrate unsized` sweep runs after it", add "V5 part B 3b, the evaluator/codegen `ref` records, lands between deref Generation B and kebab-case as short PRs (§5f decision 37)."
- **v0.2.79 row:** the opening becomes "**V5 Generation B and the last of part B (§5f decision 37), first in order:** `Token`, `AstExpr`, `EvalValue` as read-only `Rc`, then the parser drops `ref`/`atomic` (E0009; the BK_REF/BK_ATOMIC arms; LSP keywords; vscode grammar; the hints; the 160 `is_reference_semantics`/`is_atomic_rc` sites reread as cell-payload flags; the kept-list tests from #1788 deleted or rewritten; the 13 cli fixtures; the effect records' `Copy`), then K7/K4 if not already landed. The cut waits for the parser PR until 2026-12-19." Uncertainty: "**Medium** (the three-tree retype is ~2 weeks of one lane; a slip is +1)".
- **§3 Count:** add "Since 2026-11-09 (§5f decision 37): still 12; V5 Generation B rides v0.2.79 instead of v0.2.77 and adds no cut; the pessimistic +1 for a slipped drop sits beside the S1 +1."
- **§4 row "V5 Generation B":** "v0.2.79, after the `Token`/`AstExpr`/`EvalValue` retype (§5f decision 37)"; seed column "no: tree-gated (src/std/tests `ref`-free)". Row "Effect records derive `Copy`": v0.2.79 with it.
- **Plan §V5 "Split of 2026-11-02"** gains "**Amended 2026-11-09 (schedule §5f decision 37):** Generation B moves to v0.2.79, behind the retype of the three shared trees; the parser drop is tree-gated, not seed-gated." The "Generation B" bullet's "527 sites in 73 files" becomes "the `is_reference_semantics`/`is_atomic_rc` sites (160 on 2026-11-09)".
- **`V5_PART_B_CLASSIFICATION.md`:** a "Batches (2026-11-09)" note listing 3a/3b/3c/3d/3e by release as in §3; `Token`'s row keeps "`Rc(S)` unless the emit-diff shows a plain struct within noise".
- **VERDICTS-24 "v0.2.77's parser drops `ref`" and #1788's "Kept for the v0.2.77 parser PR":** read as v0.2.79 (a one-line note in the PR body's "Deferred", no rewrite of the record).
- **Decision 28:** the clause "because it needs a seed carrying the ref-declaration migration" is superseded by decision 37's first sentence.

---

## 8. Actions, with owners

1. **Coordinator, today:** apply §7 to the schedule, the plan and the classification doc (one plans PR); re-point #1788's Deferred note; stop any plan to open the parser PR in v0.2.77.
2. **Any idle agent, v0.2.77:** the two PR-3 test files; 3a as a rider (gate: `check ./src`, the build, the importing `tests/internal` files, fmt); never block the cut on it.
3. **Docs lane, from now:** K7/K4 as docs-only PRs, bilingual, "removed in v0.2.79".
4. **V5 lane, v0.2.78, after deref Gen B merges:** 3b in 4–6 short PRs, `VcSort` first as the `Rc`-enum rehearsal; all merged before kebab-case opens; yo-http-benchmark's `ref`-free check on the `module-names` README stage.
5. **V5 lane, v0.2.79, on the post-rename tip:** build the local `rc-clone` tool binary; 3c → 3d → 3e, one PR each, byte-identical-C gate against each merge base; then the parser PR; then the skill-tree goldens and the cheatsheet.
6. **Release manager:** v0.2.77's notes carry the Retracted-claims bullet of §5 if an earlier note named the removal release; v0.2.79 is cut on the first green battery after the parser PR merges, 2026-12-19 at the latest.
