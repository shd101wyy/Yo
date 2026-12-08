# VERDICTS-100 — the generators decision at v0.2.86 (Fable 5.2, 2026-12-08)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's; the two items it decides provisionally are marked "For the maintainer". The plan edits of "Text to paste" are applied in `issues/questions/2026-11-28-generators-on-frames.md`, `plans/backlog/GENERATORS.md`, `plans/backlog/COROUTINES.md`, `plans/backlog/LEXICAL_HANDLERS.md`, `plans/backlog/POST_VBD_PLAN.md` and `plans/ROADMAP.md`.

Fact base: `origin/develop` `84f9882de`; `origin/v0286/afa7` `7d99ebde2`; the v0.2.85 seed; GENERATORS.md §6 and §9–§11; COROUTINES.md §5 and §9–§11; LEXICAL_HANDLERS, POST_VBD_PLAN, ROADMAP; the lanes `v86-afa7.md` and `v86-e6c.md`; VERDICTS-97 and -98. New, in `vgen-probes/` beside this file (the coordinator's directory): `p1_step_shape.yo` with its emitted C (`a.out.c`), `bench/model-run.txt` (G-0c's C models re-run; callgrind, since `perf` is absent here), `bench/gen_ai.c` (W6 with the step forced inline), `corpus-run/` (the model corpus re-run). Nothing in the repository was edited. **measured** = run today; **read** = from the source or a plan; *Judgment* marks an assessment.

## Verdict

**(a) Adopt `gen` now.** Conditions 1, 4 and 5 are met. G-1 is written from the v0.2.86 cut as a draft stacked on E-6c-2 and merges in v0.2.87 behind two gates measured on its own branch build: **M1**, §9.2's benchmark table, and **M2**, §9.3's gate run. They are conditions 2 and 3; both are numbers set below, so no further verdict is needed.

| What fails | What happens | What 0.3 ships |
| --- | --- | --- |
| M1 after its one repair round, or a non-recursive generator allocates | G-1 stays a draft; nothing merged, nothing to revert. G-1…G-4, C-1…C-4 and LH-4 leave the v0.2.87–90 rows for v0.3.x. The question doc stays open with the table | errors as values and allocation-free async; no `gen`, no `coro` |
| M2's E1 (the value form) | The same, and the question reopens on Q6 (the place form). `coro`'s C6 is the same rule, so the body is not built "as C-1's base" either | the same |
| M2's E2 or E3 after its one repair round | The same | the same |
| The scope run on v0.2.88 (all eight tasks) reads badly | Nothing reverts. G-4's docs, pack and diagnostics change; Q5 and Q11 are revisited | unchanged |
| G-1 passes but merges after the v0.2.87 cut | G-2…G-4 move one release; C-1…C-4 and LH-4 move to v0.3.x | `gen`, no `coro` |
| G-1 is not merged by the v0.2.88 cut | G-4 would pass the freeze: everything moves to v0.3.x | no `gen`, no `coro` |

**For the maintainer, decided provisionally.** (1) I read "the eval shows models write it more reliably" as correctness no worse plus at least 20% fewer lines: E-a's 119/120 against 119/120 puts a 10-point margin out of reach whatever `gen` is. This relaxes a gate approved as hard on 2026-12-01. (2) The two slip rows above change what 0.3 contains; the alternative is to move the freeze.

*Judgment:* adopt-with-merge-gates is the right call, 80%. G-1 passes both gates, 60% (M1 75%, M2 80%). `gen` in 0.3, 55%; `coro` in 0.3, 35%.

## Conditions 1–5

| | Would stop it | Evidence | State |
| --- | --- | --- | --- |
| 1 | A negative row the rules cannot reject | **measured**: `tests/generators/model-corpus.test.yo` from `84f9882de` on the v0.2.85 seed, 120 of 120 (39 positive and 81 negative rows in `corpus.tsv`; 2 min 32 s). §9.5: with its rule ablated every negative row but two reads a dangling or stale reference, and those two are Q11's. One stale code: the corpus names E0940 for a missing `From` (it is E0935, and AFA-7 retires E0940); fix it before `target` mode | **met** |
| 2 | Compiler output misses §9.2 after one repair round, or allocates | Needs a G-1 build. The model (**measured**, same counts as §9.5): natural build ≤ 1.26 everywhere but W2/gcc 1.56 and W6/clang 5.47. W6/clang is an inlining decision, not the lowering: with the step `always_inline` it is 9.50 against 9.50, 1.00 (`gen_ai.c`). Out of line a single generator costs −1 to +19 instructions per `next` over the hand-written one | **merge gate M1** |
| 3 | No authorship gain, or G6 fails | Needs a G-1 build. E-a: 119/120 both arms; K at 0.63 of H's lines, 0.78 of its time. E-a tests no G6, no laziness, no consumer stepping | **merge gate M2** |
| 4 | AFA's shape cannot be shared | "AFA-7 shape" below. The parts relied on are AFA-3…6's, already on develop; AFA-7's codegen diff removes cases (the cell fallback, `FrameInfo.embeddable`) and changes none of them, so this holds whether or not AFA-7 clears its final gate | **met**, with four things G-1 must not inherit |
| 5 | No program asks | The maintainer's request of 2026-12-01 | **answered** |

## Q1 thresholds

All *Judgment*; fixed now, before any G-1 table exists. These two tables replace §9.2's gate table and §9.3's reading table.

**§9.2 (M1).** Both arms are Yo source compiled by the G-1 branch build at `--optimize 2`; user-space instructions per item, generator ÷ hand-written `Iterator`; gcc 14 and clang 21. "Natural" leaves the C compiler free to inline `next`. "Out of line" consumes both arms through `Box(Dyn(Iterator(Item := T)))`. Ratios are not gated out of line: on a 4-instruction loop a ratio measures the loop (W1/clang 1.50 is +9 instructions).

| Row | Natural | Out of line | Model today (gcc, clang) |
| --- | --- | --- | --- |
| W1, W3, W4, W5 (stack as a local) | ≤ 1.25, both compilers | generator − hand ≤ 24 instructions per item, both compilers | natural ≤ 1.18; out of line +5/+9, +2/−1, +3/+4, +11/+6 |
| W6 (owned buffer, drop glue) | ≤ 1.25, both compilers; the emitter owns an inlining policy for the step | ≤ 24 | natural 0.92, 5.47 (1.00 inlined); out of line +19/+12 |
| W2, W7 | ≤ 1.5 under clang; recorded under gcc; W2 investigated above 2.0 | recorded | 1.56/0.62, 1.26/0.24 |
| Allocations per item, every row but boxed recursion | 0 beyond the hand-written arm's | | 0 |
| `sizeof` the frame | W1, W3, W4 ≤ hand + 8 bytes; W6 ≤ hand + 16 (one drop flag) | | +8 each |
| Boxed recursion, leaf-direct | recorded (with G-2) | | 17–30, 2.5–2.7 |

**"One repair round"** (condition 2). Round 0 is the first complete table on the G-1 branch build. If a gated cell misses, the author gets one change set to the emitter, inside the G-1 PR; the benchmark sources, the hand-written twins and these thresholds are frozen from round 0. Then the complete table is measured once more, every cell. A gated cell that still misses fails condition 2; there is no third table. A measurement fault shown in both arms (as G-0c's W4 and W6 corrections were) is fixed once and restarts round 0. The round ends at the v0.2.88 cut whatever its state.

**§9.3 (M2), the gate run.** On the G-1 branch build: arms H and K, guides of equal length (within 10% in words; E-a's were 183 and 303) with the same worked example, three model tiers, ten samples per model, arm and task, one attempt and up to three repair rounds. Six tasks, the ones a G-1 build supports in full: `flatten`, `runs`, `chunks`, **owned source**, **merge**, the **unbounded sequence** through `take`. That is 180 runs an arm.

| Gate | Passes when | Why this number |
| --- | --- | --- |
| **E1**, the value form | Owned source, arm K (30 runs): not both of "more than 25% of first attempts fail on G6" and "fewer than 80% of those pass after one repair round" | VERDICTS-97's row, unchanged. If only the first half holds, E1 passes and Q11 is priced for v0.3.x |
| **E2**, correctness no worse | K's pooled first-attempt pass rate ≥ H's − 5 points, and K's pass rate within three rounds ≥ H's − 2 points | At 180 an arm and rates near 95% the standard error of the difference is 2.3 points |
| **E3**, the gain | Passing K solutions average ≤ 0.80 of H's lines | E-a: 0.63 |

E2 and E3 share one repair round: the diagnostics' wording and help, `yo explain` and guide K may change (rules, tasks, grader and guide H are frozen), then both arms run again with fresh samples. E1 has none: its definition already contains the repair. K ≥ H + 10 points is recorded as "a correctness gain" and gates nothing.

**The scope run** (not a gate), on the v0.2.88 release: all eight tasks (`in_order` needs G-2's `Box(I) <: Iterator` for G12's repair, the tokenizer G-3's `try`) and a ninth, `flatten` yielding `&String` (Q8, restated). Its diagnostics-by-code table shapes G-4, as COROUTINES §9's rows 2 and 3 shape C-4.

## AFA-7 shape

**Shareable** (*Judgment*, 80%): codegen stays in VERDICTS-97's 500–800 lines, at its upper end, not twice that. **Measured** on v0.2.85 (`p1_step_shape.yo`): the step AFA emits for a body with an `i32` and a `String` crossing an await in a loop is `int <p>_step(<p>_frame* sm, T* __yo_res, task*)`: `goto __yo_dispatch`, the body once, `sm->__yo_fs = k; … return; __yo_resume_k: ;` at the suspension, and the `switch` at the end. That is §6's `next` with a different suspension.

| G-1 reuses, with the suspension kind as a parameter | Where |
| --- | --- |
| The suspension walk. It already takes a detector, written for two kinds (await and the deleted effect call); `yield` is a third | `src/evaluator/shared/suspension-analysis.yo`: `SuspensionPointDetector`, `analyze_suspension_points`; `detect_await_expr_` in `evaluator/async/await-analysis.yo` is the pattern |
| Liveness, which decides the fields; slot sharing | `src/codegen/async/state-machine.yo`: `compute_cross_boundary_variables` (reads positions from `AwaitPoint.base`, the shared `SuspensionPoint`), `compute_overlapping_slots` |
| The single-pass step: state numbering, labels, dispatch at the end, `sm->` slot resolution | `generate_async_block_resume_function_inline` (its `_step` half), `sm_lowering_next_state`, `sm_lowering_push_suspension` (`functions/context.yo`), `sm_slot_of` (`state-machine-naming.yo`) |
| Operands held across a suspension in one expression (COROUTINES §5's unnamed crossing values) | `collect_operand_holds`, `src/codegen/exprs/async.yo` |
| Early exits: the drops, then the finished state | `src/codegen/exprs/return.yo` with `emit_async_future_completion`. **Measured:** a `return` in an `if` in a `while` after an await runs clean under ASan on v0.2.85, so §6 item 6's premise is narrower than stated; G-1 finds the shape `std/http/wire.yo:643` still names |
| Drop flags: `__yo_mv_<field>`, set to 1 at init, cleared at a store, set at a move or a scope-end drop. This is G9's set, kept dynamically; G9's "static per state" becomes "a flag per drop-bearing slot" | `note_sm_move_flag_field`, `sm_move_flag_of`, `_unless_moved_out`, `_rc_field_drop_line` |
| The cycle check: G12 is one more edge kind, as AFA-7 added `scoped`; it follows a local bound from a call | `await_graph_note_await`, `await_graph_note_binding`, `await_graph_next_cycle` (E0936 and its box repair) |
| Struct ordering and `--max-frame-size` | `_build_deferred_deps`, `flush_sm_struct_definitions`, `emit_max_frame_size_assert` |

| G-1 must not inherit | Why |
| --- | --- |
| The suspension core and the task wrapper: `_emit_await_suspension_core`, `emit_inline_await`, the `resume` half, `generate_async_block_cancel_pending_function_inline`, `generate_async_block_constructor`, await-site fusion | Tasks, waiters, `__yo_await_slot`, the inline budget. `yield` is four lines |
| `FutureValueInfo`'s split (the value is the captures; the frame is built at start) | A generator's value is its frame. `G` is a value struct whose fields come from liveness, so liveness runs where `preregister_async_block_types` runs, before any type holding `G` is emitted, and `get_size_of_type(G)` answers `.None` (`evaluator/builtins/sizeof.yo`'s C-`sizeof` path) |
| `<p>_frame_walk` as written | It is the abort protocol: resumable, counted in `__yo_walk`, stopping at `__yo_abort_walk_lingers()`. A generator's drop is its `local_drop_lines`, straight through |
| The frame's fixed fields and a flag on every named local (`emit_async_block_struct_definition`) | **Measured:** `int __yo_walk`, `void* __yo_await_slot`, the `Io` slot, and `uint8_t __yo_mv_var_i` beside an `i32`, with `sm->__yo_mv_var_i = 0` after each `i = i + 2`. For W1 that breaks the frame bound and adds a store per item. Flag only slots whose type has drop glue |

G7's `Send`/`Sync` and G6 need the crossing set at check time, and the liveness is codegen's. The evaluator has the walk's `captured_variables`, a superset; judging over it is sound and rejects more. G-1 states which set G7 means and adds the corpus row.

## Consequences for the release map

- **E-6c.** G-1 does not depend on E-6c-2 in meaning: a `gen` closure takes no parameter, so it has no `Io` slot, no row and no `io_offset`. It depends on it in text: E-6c-2 (`ee72cd9e6`, −3.1k lines) rewrites the functions G-1 parameterises (`emit_async_block_struct_definition`'s parameter slots, `FrameInfo`, `_emit_child_io_store`). So the draft branches from E-6c-2, and E-6c-2 merges first in v0.2.87. G-1 was never due before the v0.2.86 seed.
- **v0.2.87 holds three lanes in `state-machine.yo` and `async.yo`:** E-6c-2, AFA-8, G-1. Order: E-6c-2; then **G-1a**, the kind parameter with no language change (its gate is the empty emit-diff of `src/main.yo`); then AFA-8 and **G-1b** (the feature, with M1 and M2) side by side. The benchmarks (`scripts/bench/generators.yo`, `scripts/bench-generators.sh`) move from G-2 to G-1b.
- **`yield`.** AFA-8 reshapes the executor entry `yield`, and G-1 renames it. The `IoVTable` label is renamed once, by whichever lane's generation pair comes first; the lanes agree before either starts. In Generation A the compiler reserves `yield` and `gen` as call heads and binding names and still accepts `yield` as that field's label; Generation B (v0.2.88) renames it in the prelude.
- **Positions now due.** Q5: G14 as written; the tokenizer task records it in the scope run. Q6: only if E1 fails. Q7: an error, and `size_of(G)` is not a compile-time constant. Q8 (restated): not a G-1 prerequisite; `gen-yield-borrowed-element` must pass in `target` mode, and the ninth task measures the rest. Q11: not in G-1; G6 stays strict, priced after M2. Q12: `flatten` is in G-1's gate, as planned. Q2, Q3, Q4 (elided form only in G-1), Q9, Q10, Q13 and §8's count of four stand.
- **COROUTINES §9 row 4** reads "G-1 is merged behind M1 and M2". **LH-4** follows `coro`.

## Text to paste

**(i) Question doc, a new last section.** The doc stays in `issues/questions/` until G-1 merges, then moves to `issues/fixed/`.

> ## Verdict
>
> **Adopted 2026-12-08 (VERDICTS-100): Yo adds generators, lowered on the frame code of ALLOCATION_FREE_ASYNC.** Of the entry condition, the model is sound (120 of 120 corpus rows) and AFA's frame code is shareable. The other two are gates on G-1's merge, measured on its own build: the compiler benchmarks ([`GENERATORS`](../../plans/backlog/GENERATORS.md) §9.2) and the authorship eval's gate run (§9.3: G6 on an owned source, correctness no worse than a hand-written `Iterator`, at most 0.80 of its lines). If a gate fails after its one repair round, G-1 does not merge, v0.3.0 ships errors as values and allocation-free async, `gen` and `coro` move to v0.3.x, and this question stays open with the numbers.

**(ii) GENERATORS.md.** Status line, first sentence: `**Status: ADOPTED 2026-12-08 (VERDICTS-100), not built; G-1 (v0.2.87) merges behind two gates on its own build, §9.2's table and §9.3's gate run (§9, "The decision").**` Replace "Nothing is built and nothing is adopted. The decision stays where the question puts it: … on the entry condition of §9." with "Nothing is built. The decision was taken at v0.2.86 on conditions 1, 4 and 5; conditions 2 and 3 are G-1's merge gates." Replace §9.2's gate table and §9.3's reading table with the two tables of "Q1 thresholds" above, each with its paragraph. Replace §9, "The decision":

> ### The decision
>
> **Taken 2026-12-08 (VERDICTS-100): `gen` is adopted.** G-1 is a draft stacked on E-6c-2 and merges in v0.2.87 when M1 and M2 pass on its branch build. Each gate is a number, so no further verdict is needed.
>
> | | Would have stopped it | State |
> | --- | --- | --- |
> | 1 | The model finds a negative row the rules cannot reject | Did not fire: 120 of 120 rows on `84f9882de` |
> | 2 | The compiler's output misses §9.2 after one repair round, or a non-recursive generator allocates | **Merge gate M1** |
> | 3 | No authorship gain, or G6 failing | **Merge gate M2**: §9.3's E1, E2 and E3. The eight-task run on v0.2.88 shapes G-4 and gates nothing |
> | 4 | AFA lands in a shape the lowering cannot share | Did not fire. G-1 reuses the suspension walk, the liveness, the single-pass step, the drop flags, the early-exit drops and the await graph. It does not inherit the task wrapper, the abort walk, the captures-only value or a move flag on every local |
> | 5 | No program asks for generators | Answered by the maintainer's request of 2026-12-01 |
>
> - **If M1 or M2 fails after its repair round,** G-1 stays a draft and nothing is reverted. G-1…G-4, C-1…C-4 and LH-4 move to v0.3.x; v0.3.0 ships errors as values and allocation-free async. A failure of E1 reopens Q6.
> - **Slip.** G-1 merged after the v0.2.87 cut: `coro` (C-1…C-4, LH-4) moves to v0.3.x. Not merged by the v0.2.88 cut: `gen` moves too.
> - **§6, "The general body", item 6:** a `return` inside a loop after an await already lowers (v0.2.85); G-1 covers the shape `std/http/wire.yo:643` names. **G9:** the set is kept by a flag per drop-bearing slot, AFA's `__yo_mv_` flags, not by a per-state table.

In §10: G-1's row becomes G-1a (the kind parameter; gate: the empty emit-diff) and G-1b (the feature and the benchmarks; gates: `target` mode, ASan, M1, M2); "the benchmarks" leaves G-2's row, which keeps the boxed-recursion row; the row "The decision" reads "Taken 2026-12-08: adopted; §9".

**(iii) §11, the Q1 row.**

> | **Q1** | §9.2's and §9.3's thresholds | Set 2026-12-08 (VERDICTS-100), before any G-1 table: §9.2's table with its repair-round rule, and §9.3's gates E1–E3. "More reliably" is read as correctness no worse (within 5 points on first attempt) at no more than 0.80 of the lines, because E-a's 119/120 in both arms leaves no room for a 10-point margin |

**(iv) ROADMAP.md,** one fragment per place.

- v0.2.86 row: `the generators decision` → `the generators decision (taken 2026-12-08: gen adopted; G-1 merges on its benchmark table and its eval gate run)`
- v0.2.87 row: `G-1 (the general suspendable body)` → `G-1 (the general suspendable body: G-1a the suspension-kind parameter, G-1b gen behind the benchmark and eval gates of GENERATORS §9; after E-6c-2)`
- v0.2.88 row: `G-2, G-3,` → `G-2, G-3, G-1's Generation B (the IoVTable entry yield renamed), the eval's eight-task scope run,`
- v0.2.89 row: `G-4;` → `G-4 (shaped by the scope run);`
- Below the table: `If the generators decision at v0.2.86 says no, v0.3.0 ships errors as values and allocation-free async, and gen and coro move to v0.3.x.` → `gen was adopted at v0.2.86 behind two gates on G-1's merge; if a gate fails, or G-1 is not merged by the v0.2.88 cut, v0.3.0 ships errors as values and allocation-free async and gen and coro move to v0.3.x; if G-1 merges after the v0.2.87 cut, coro alone moves.`
- Lane A: `decision at v0.2.86, after AFA-7/E-5, gated on the model, the benchmarks and the eval; G-1 (v0.2.87) builds the general suspendable body.` → `adopted 2026-12-08 (the model sound, AFA's frame code shareable); G-1 (v0.2.87) builds the general suspendable body and merges on the compiler benchmarks and the eval's gate run.`

**(v) Other plans.**

- COROUTINES.md, status line: `C-1 builds on G-1's general body; if the generators decision at v0.2.86 does not adopt gen, that body is still built, as C-1's base.` → `gen was adopted on 2026-12-08 behind two gates on G-1's merge (GENERATORS §9). C-1 builds on G-1's general body; if G-1 does not merge, C-1…C-4 move to v0.3.x with it, and if it merges after the v0.2.87 cut they move alone.` §9, row 4, evidence: `G-1 is merged behind its gates M1 and M2 (GENERATORS §9), with the corpus green in target mode`.
- LEXICAL_HANDLERS.md, §10: the v0.2.86 row's last cell `E-5, E-6c; the generators decision` → `E-5, E-6c-1; the generators decision (taken: adopted)`; the bullet "If the generators decision at v0.2.86 says no…" → `gen was adopted on 2026-12-08 behind two gates on G-1's merge. If G-1 does not merge in v0.2.87, tier 1 is unaffected and LH-4 moves to v0.3.x with coro.`
- POST_VBD_PLAN.md, §4: the paragraph's last sentence → the ROADMAP sentence above; the map's v0.2.87 row `AFA-8; G-1` → `E-6c-2; G-1a; AFA-8; G-1b (merge gates: GENERATORS §9)`; v0.2.88 `G-2, G-3;` → `G-2, G-3; G-1's Generation B; the eval's scope run;`.

## Amended 2026-12-08 (maintainer)

The maintainer directed, on 2026-12-08, after this verdict was merged (#2356):

> "I want generators and coroutines to be shipped before v0.3.0."

**Void.** The two fall-backs in the table above (and the matching bullet in the pasted text of GENERATORS §9): that a gate failing after one repair round leaves G-1 a draft and moves `gen` and `coro` to v0.3.x; and the slip rule: G-1 merging after the v0.2.87 cut moves `coro` to v0.3.x, and G-1 not merged by the v0.2.88 cut moves `gen` too. The question doc's last sentence about what 0.3 ships if a gate fails is void as well.

**In their place.**

- `gen` (G-1…G-4) and `coro` (C-1…C-4) ship in 0.3, before v0.3.0.
- M1 and M2 stay quality bars on G-1's merge, with the thresholds exactly as set above, including the provisional reading of M2 ("correctness no worse, at most 0.80 of the lines"). A miss no longer drops the feature: it means more repair rounds, on the lowering for M1 and on the guides and diagnostics for M2, until the bar is met.
- If G-1 or C-1 slips past its planned release, the 0.3 feature freeze (v0.2.90) and v0.3.0 move with it. Nothing moves to v0.3.x.
- The release map otherwise stays: G-1 in v0.2.87, G-2 and G-3 in v0.2.88, G-4, C-1 and C-3 in v0.2.89, C-2 and C-4 in v0.2.90.
- LH-4 (the resuming handler tier on `coro`) is not part of the directive and keeps its plan's own rule.

The verdict body above is left as delivered. The plan edits of "Text to paste" were later changed to match this section: GENERATORS §9, §10, COROUTINES, LEXICAL_HANDLERS §10, POST_VBD_PLAN §4, ROADMAP and the question doc's `## Verdict`.
